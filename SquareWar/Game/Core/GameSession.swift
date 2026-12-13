//
//  GameSession.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import simd
#if os(iOS)
import UIKit
#endif

struct InventoryItem: Equatable {
    var weapon: WeaponID
    var clip: Int
    var reserve: Int
    var silenced = false

    init(_ weapon: WeaponID) {
        self.weapon = weapon
        clip = weapon.spec.magazine
        reserve = weapon.spec.reserve
        silenced = false
    }
}

enum AimPhase: Equatable { case countdown, running, finished }

/// A running match: the player, bots, hostages, weapons, round rules, effects and the fixed 64 Hz simulation.
final class GameSession: FrameDriver {
    let config: GameConfig
    let world: World
    let hud = HUDModel()
    let input = InputManager()
    let settings = AppSettings.shared
    let audio = AudioEngine.shared
    let stats = StatsStore.shared
    let radar: RadarMap

    // Player
    var body = PlayerBody()
    var previousEye = Vec3.zero
    var yaw: Float = 0
    var pitch: Float = 0
    var health: Float = 100
    var armor: Float = 0
    var helmet = false
    var money = 16000
    var hasNightVision = false
    var nightVisionOn = false
    var defuseKit = false
    var dead = false
    var respawnTimer: Float = 0
    var playerTeam: Team = .terrorist
    var playerLine = Scoreline()
    var playerDamageFrom: [Combatant: Float] = [:]
    var spawnProtection: Float = 0
    var armsRaceLevel = 0
    var hasBomb = false
    /// Escort: the soldier the attackers must bring to a site this round.
    var vip: Combatant?
    /// Seconds the escorted soldier has spent on a site without leaving it.
    var vipExtract: Float = 0
    /// The map editor's working state.
    var editor = EditorState()
    /// Campaign: what the player did this match, for the chapter goals.
    var campaignTally = CampaignTally()
    var deathTime: Double = 0
    var killedBy: Combatant?
    var killCam: KillCamInfo?
    /// How long the camera looks at the killer after a death.
    static let killCamTime: Double = 2.5
    var killCamZoom: Float = 1
    var guide: Guide?
    var guideTimer: Float = 0
    var guidesSeen = GuideStore.seen
    /// When each team last opened a site with a flash or an HE, so only one bot throws per push.
    var entryUtilityClock: [Team: Double] = [:]

    // Inventory: 1 primary, 2 pistol, 3 knife, 5 bomb; grenades separately.
    var slots: [Int: InventoryItem] = [:]
    var grenades: [WeaponID: Int] = [:]
    var currentSlot = 3
    var currentGrenade: WeaponID = .heGrenade
    var lastSlot = 2

    // Weapon state
    var fireCooldown: Float = 0
    var reloadTimer: Float = 0
    var reloadSoundStage = 0
    var drawTimer: Float = 0
    var inspectTimer: Float = 0
    var recoilShots: Float = 0
    var timeSinceShot: Float = 10
    var zoomLevel = 0
    var triggerReleased = true
    var pinPulled = false
    var underhand = false
    var throwTimer: Float = 0
    var knifeTimer: Float = 0
    var knifeHeavy = false
    var muzzleFlash: Float = 0
    var viewKick: Float = 0
    var boltTimer: Float = 0
    var silencerTimer: Float = 0
    var burstShots = 0
    var burstHits = 0

    // Feel
    var punch = Vec2.zero
    /// Vertical field of view of the last frame, to draw the spread on screen at its true size.
    var viewFovY: Float = 1.2
    var shake: Float = 0
    var flashBlind: Float = 0
    var damageFlash: Float = 0
    var stepDistance: Float = 0
    var bobPhase: Float = 0
    var sway = Vec2.zero
    var lastLook = Vec2.zero
    var hitMarkerTimer: Float = 0
    /// Quick kills in a row and when the last one happened, for the multi-kill call-outs.
    var streakCount = 0
    var lastPlayerKill: Double = -10
    var streakSerial = 0
    var streakBanner: StreakBanner?
    var heartbeatTimer: Float = 0
    /// The kill marker on the crosshair, from 1 down to 0.
    var killMarkerTimer: Float = 0
    /// When the player was last told they hit a teammate.
    var friendlyWarningAt: Double = -10
    private var aimCheckTimer: Float = 0
    var headshotMarker = false
    var damageAngle: Double?
    var damageAngleTimer: Float = 0
    /// Enemy sounds heard recently, for the visual sound cues: where they came from, what they were and when.
    var heardSounds: [(source: Combatant, position: Vec3, kind: SoundCue.Kind, time: Double)] = []
    var wasClimbing = false

    // World
    var dummies: [Dummy] = []
    var projectiles: [GrenadeProjectile] = []
    var smokes: [SmokeCloud] = []
    var fires: [FireZone] = []
    var decoys: [DecoyBeacon] = []
    var pickups: [Pickup] = []
    var effects = EffectsSystem()
    var targets: [AimTarget] = []
    var sprays: [Spray] = []
    var rng = SeededRandom(seed: UInt64(Date().timeIntervalSince1970))

    // Match
    var match = MatchState()
    var bots: [Bot] = []
    var hostages: [Hostage] = []
    var bomb: BombState = .none
    var bombTimeLeft: Float = 0
    var bombBeepTimer: Float = 0
    var plantProgress: Float = 0
    var defuseProgress: Float = 0
    var spectating: Int?
    var radioMenu: Int?
    var chat: [ChatEntry] = []
    var spotted: [Int: Double] = [:]
    var moneyPopups: [MoneyPopup] = []
    var matchXP = 0
    var deathmatchTimeLeft: Float = MatchRules.deathmatchTime
    var flags: [Team: FlagState] = [:]
    var waveBreak: Float = 0
    var hillIndex = 0
    var hillTimer: Float = MatchRules.hillMoveTime
    // Network
    var remoteInputs: [Int: NetInput] = [:]
    var remotePressed: [Int: Set<String>] = [:]
    var snapshotAccumulator: Float = 0
    var netTick: UInt32 = 0
    var hostShots: UInt16 = 0
    var inputAccumulator: Float = 0
    var inputSequence: UInt32 = 0
    var clientPressed: Set<GameAction> = []
    var lastSnapshotTick: UInt32 = 0
    var mySoldier: Int?
    var netTargets: [Vec3] = []
    var lastShots: [UInt16] = []
    var clientBannerMVP: String?
    var pingAccumulator: Float = 0
    /// Round trip in milliseconds: to each peer on the host, to the host on a client.
    var peerPing: [String: Int] = [:]
    var netPings: [Int: Int] = [:]
    var bombWasPlantedThisRound = false
    var lastObjectiveBy: Combatant?
    var clutchEnemies = 0
    var nav: NavGrid? { world.nav }
    var onEvent: ((GameEvent) -> Void)?
    var mission: MissionRun?

    // Aim training
    var aimPhase: AimPhase = .countdown
    var aimCountdown: Float = 3.5
    var aimTimeLeft: Float = 60
    var aimScore = 0
    var aimHits = 0
    var aimShots = 0
    var aimReactionTotal: Double = 0

    // Loop
    var accumulator: Float = 0
    var time: Float = 0
    var clock: Double = 0
    var worldReady = false
    var paused = false { didSet { hud.set(\.paused, paused) } }
    var buyOpen = false { didSet { hud.set(\.buyOpen, buyOpen) } }
    var heldActions: Set<GameAction> = []
    var pendingPressed: Set<GameAction> = []
    var moveInput = Vec2.zero
    var killFeed: [KillFeedEntry] = []
    var damageFeed: [DamageEntry] = []
    var sessionStart = Date()
    /// Kills since the player last died, for the best streak.
    var lifeKills = 0
    var hudTimer: Float = 0
    var finishedSaved = false
    private var isShutDown = false

    static let tick: Float = 1 / GameConstants.tickRate

    var mode: GameMode { config.mode }
    var isAimLab: Bool { mode == .aimLab }
    var isRoundBased: Bool { mode.isRoundBased }
    var hasMatch: Bool { mode.hasBots }
    var frozen: Bool { isRoundBased && match.phase == .freeze }
    var matchOver: Bool { match.phase == .matchOver }

    var activeWeapon: WeaponID {
        if currentSlot == 4 { return currentGrenade }
        if currentSlot == 5 { return hasBomb ? .c4 : .knife }
        return slots[currentSlot]?.weapon ?? .knife
    }

    var activeSpec: WeaponSpec { activeWeapon.spec }

    init(config: GameConfig, world: World) {
        self.config = config
        self.world = world
        if let seed = config.seed { rng = SeededRandom(seed: seed) }
        // Wingman is played on one site only: the first.
        if config.mode == .wingman && world.sites.count > 1 {
            world.sites = [world.sites[0]]
            world.holdSpots = Array(world.holdSpots.prefix(1))
        }
        radar = RadarMap(world: world)
        effects.quality = settings.effectiveParticles.multiplier
        effects.maxParticles = Int(1500 * settings.effectiveParticles.multiplier)
        if mode == .freeTraining {
            dummies = world.dummySpots.enumerated().map { Dummy(spot: $1, index: $0) }
        }
        hud.infiniteMoney = mode == .freeTraining || mode.givesLoadout
        hud.mode = mode
        world.snapshotOriginal()
        if config.network == .client {
            setupClient()
        } else if hasMatch {
            setupMatch()
        } else {
            spawn()
        }
        setupNetwork()
        if let id = config.mission {
            mission = MissionRun(id: id)
            mission?.begin(in: self)
        }
        input.onPause = { [weak self] in self?.togglePause() }
        input.onBuyToggle = { [weak self] in self?.toggleBuy() }
    }

    // MARK: Lifecycle

    /// Puts the player at a spawn with the gear of the mode.
    func spawn() {
        let spawnPoint = playerSpawnPoint()
        body = PlayerBody()
        body.position = spawnPoint.position
        previousEye = body.eyePosition
        yaw = spawnPoint.yaw
        pitch = 0
        health = 100
        dead = false
        flashBlind = 0
        damageFlash = 0
        spectating = nil
        killedBy = nil
        killCam = nil
        playerDamageFrom = [:]
        plantProgress = 0
        defuseProgress = 0
        switch mode {
        case .aimLab:
            slots = [3: InventoryItem(.knife), 1: InventoryItem(.ak47), 2: InventoryItem(.usp)]
            armor = 0
            helmet = false
            grenades = [:]
            currentSlot = 1
        case .freeTraining:
            slots = [3: InventoryItem(.knife), 1: InventoryItem(.ak47), 2: InventoryItem(.glock)]
            grenades = [.heGrenade: 1, .flashbang: 2, .smokeGrenade: 1, .incendiary: 1, .decoy: 1]
            armor = 100
            helmet = true
            currentSlot = 1
        case .survival:
            if slots[1] == nil && slots[2] == nil {
                slots = [3: InventoryItem(.knife), 2: InventoryItem(playerTeam.startPistol)]
            } else {
                slots[3] = InventoryItem(.knife)
            }
            currentSlot = slots[1] != nil ? 1 : 2
            spawnProtection = MatchRules.spawnProtection
        case .teamDeathmatch, .kingOfTheHill, .captureTheFlag, .freeForAll:
            if slots[1] == nil && slots[2] == nil {
                slots = [3: InventoryItem(.knife), 2: InventoryItem(playerTeam.startPistol),
                         1: InventoryItem(playerTeam == .terrorist ? .ak47 : .m4a1)]
            } else {
                for s in [1, 2] { if let item = slots[s] { slots[s] = InventoryItem(item.weapon) } }
                slots[3] = InventoryItem(.knife)
            }
            armor = 100
            helmet = true
            currentSlot = slots[1] != nil ? 1 : 2
            spawnProtection = MatchRules.spawnProtection
        case .armsRace:
            giveArmsRaceWeapon()
            armor = 100
            helmet = true
            spawnProtection = MatchRules.spawnProtection
        case .bombDefusal, .hostageRescue, .escort, .wingman:
            break
        }
        lastSlot = slots[2] != nil ? 2 : 3
        drawTimer = activeSpec.drawTime
        reloadTimer = 0
        zoomLevel = 0
    }

    func playerSpawnPoint() -> SpawnPoint {
        let list = mode == .freeForAll ? world.spawnsT + world.spawnsCT : (playerTeam == .terrorist ? world.spawnsT : world.spawnsCT)
        guard !list.isEmpty else { return SpawnPoint(position: world.center, yaw: 0) }
        if mode.respawnsInMatch {
            return safestSpawn(in: list)
        }
        return list[0]
    }

    /// The spawn point furthest from every living enemy.
    func safestSpawn(in list: [SpawnPoint]) -> SpawnPoint {
        let enemies = bots.indices.filter { bots[$0].alive && hostile(.player, .bot($0)) }.map { bots[$0].body.position }
        guard !enemies.isEmpty else { return list[rng.int(list.count)] }
        return list.max { a, b in
            (enemies.map { simd_distance($0, a.position) }.min() ?? 0) < (enemies.map { simd_distance($0, b.position) }.min() ?? 0)
        } ?? list[0]
    }

    func giveArmsRaceWeapon() {
        let weapon = MatchRules.armsRaceLadder[min(armsRaceLevel, MatchRules.armsRaceLadder.count - 1)]
        slots = [3: InventoryItem(.knife)]
        if weapon != .knife { slots[weapon.spec.category.slot] = InventoryItem(weapon) }
        grenades = [:]
        currentSlot = weapon.spec.category.slot
        weaponChanged()
    }

    func start() {
        input.start()
        if AppSettings.shared.matchMusic && !config.editing {
            audio.startMusic(config.campaign != nil ? .campaign : .match)
        } else {
            audio.stopMusic()
        }
        audio.startAmbience(config.map.ambience)
        sessionStart = Date()
    }

    func shutdown() {
        // Leaving calls this, and so does the game screen going away right after.
        guard !isShutDown else { return }
        isShutDown = true
        if isEditing && editor.dirty { saveEditedMap() }
        input.stop()
        audio.stopEffects()
        audio.stopAmbience()
        saveTrainingTime()
        stats.save()
    }

    /// The app goes to the background: pause (unless others play on), and save now,
    /// because the system may end a suspended app without warning.
    func suspend() {
        guard !isShutDown, worldReady else { return }
        if buyOpen { toggleBuy() }
        radioMenu = nil
        if !paused && config.network == nil && hud.aimResult == nil && !matchOver {
            paused = true
            releasePointer()
        }
        if isEditing && editor.dirty { saveEditedMap() }
        saveTrainingTime()
        stats.save()
    }

    /// Back in the foreground: the time away does not count as time played.
    func resumeFromBackground() {
        sessionStart = Date()
    }

    func worldDidLoad() {
        guard !worldReady else { return }
        worldReady = true
        hud.set(\.loading, false)
        audio.play(hasMatch ? .roundStart : .draw)
        #if os(macOS)
        capturePointer()
        #else
        hud.set(\.captured, true)
        #endif
        if isEditing { startEditor() }
    }

    func capturePointer() {
        guard worldReady, !paused, !buyOpen, hud.aimResult == nil, !matchOver else { return }
        #if os(macOS)
        input.capture()
        hud.set(\.captured, true)
        #endif
    }

    func releasePointer() {
        #if os(macOS)
        input.release()
        hud.set(\.captured, false)
        #endif
    }

    func togglePause() {
        if buyOpen { toggleBuy(); return }
        if radioMenu != nil { radioMenu = nil; return }
        guard hud.aimResult == nil, !matchOver else { return }
        paused.toggle()
        audio.play(paused ? .uiBack : .uiClick)
        if paused { releasePointer() } else { capturePointer() }
    }

    var canBuyNow: Bool {
        guard !dead, !matchOver, !config.spectator else { return false }
        switch mode {
        case .freeTraining, .teamDeathmatch, .kingOfTheHill, .captureTheFlag, .freeForAll: return true
        case .survival: return waveBreak > 0
        case .aimLab, .armsRace: return false
        case .bombDefusal, .hostageRescue, .escort, .wingman:
            guard match.buyTimeLeft > 0, match.phase == .freeze || match.phase == .live else { return false }
            let spawnList = playerTeam == .terrorist ? world.spawnsT : world.spawnsCT
            return spawnList.contains { simd_distance(Vec2($0.position.x, $0.position.z), Vec2(body.position.x, body.position.z)) < 11 }
        }
    }

    func toggleBuy() {
        guard !paused, worldReady, hud.aimResult == nil, !matchOver else { return }
        if !buyOpen && (dead || !canBuyNow) {
            audio.play(.deny)
            return
        }
        buyOpen.toggle()
        // The menu opens with what can be bought already worked out.
        hudTimer = 1
        updateHUD(dt: 0)
        audio.play(buyOpen ? .uiClick : .uiBack)
        if buyOpen { releasePointer() } else { capturePointer() }
    }

    func restart() {
        paused = false
        buyOpen = false
        pickups.removeAll()
        projectiles.removeAll()
        smokes.removeAll()
        fires.removeAll()
        decoys.removeAll()
        targets.removeAll()
        sprays.removeAll()
        effects = EffectsSystem()
        effects.quality = settings.effectiveParticles.multiplier
        killFeed.removeAll()
        chat.removeAll()
        aimPhase = .countdown
        aimCountdown = 3.5
        aimTimeLeft = 60
        aimScore = 0
        aimHits = 0
        aimShots = 0
        aimReactionTotal = 0
        finishedSaved = false
        hud.set(\.aimResult, nil)
        hud.set(\.matchResult, nil)
        for i in dummies.indices { dummies[i].respawn() }
        world.restoreOriginal()
        if hasMatch {
            setupMatch()
        } else {
            spawn()
        }
        if let id = config.mission {
            mission = MissionRun(id: id)
            mission?.begin(in: self)
        }
        capturePointer()
    }

    func saveTrainingTime() {
        let elapsed = Date().timeIntervalSince(sessionStart)
        let inMatch = hasMatch
        stats.update { if inMatch { $0.playSeconds += elapsed } else { $0.trainingSeconds += elapsed } }
        sessionStart = Date()
    }

    func emit(_ event: GameEvent) {
        switch event {
        case .kill:
            lifeKills += 1
            let streak = lifeKills
            stats.update { $0.bestKillStreak = max($0.bestKillStreak, streak) }
        case .death:
            lifeKills = 0
        default:
            break
        }
        onEvent?(event)
        if config.campaign != nil { campaignTally.count(event) }
        mission?.handle(event, in: self)
        Progression.shared.handle(event)
    }

    // MARK: Frame

    func frame(dt: Float, aspect: Float) -> FrameData {
        clock += Double(dt)
        let active = worldReady && !paused && !buyOpen && hud.aimResult == nil && !matchOver
        let sensitivity = Float(settings.mouseSensitivity) * (zoomLevel > 0 ? Float(settings.zoomSensitivity) * zoomFactor : 1)
        var frameInput = input.poll(dt: dt, sensitivity: sensitivity, invertY: settings.invertY)
        if frameInput.wasPressed(.pause) { togglePause() }
        if frameInput.wasPressed(.buy) { toggleBuy() }
        if !active { frameInput = InputFrame() }
        if active && !dead {
            applyAimAssist(to: &frameInput.look, dt: dt)
            yaw += frameInput.look.x
            pitch = MathX.clamp(pitch + frameInput.look.y, -1.54, 1.54)
            lastLook = frameInput.look
        } else {
            lastLook = .zero
        }
        heldActions = frameInput.held
        if active && settings.autoFire, aimAssistTarget() { heldActions.insert(.fire) }
        pendingPressed.formUnion(frameInput.pressed)
        if isNetClient { clientPressed.formUnion(frameInput.pressed) }
        moveInput = frameInput.move
        hud.set(\.showScoreboard, frameInput.held.contains(.scoreboard))

        // A network match cannot stop for one player: the menu opens over it and only that player's controls stop.
        if worldReady && (!paused || config.network != nil) {
            accumulator += dt
            var steps = 0
            while accumulator >= Self.tick && steps < 6 {
                previousEye = body.eyePosition
                tick(Self.tick)
                accumulator -= Self.tick
                steps += 1
                pendingPressed.removeAll()
            }
            if steps == 6 { accumulator = 0 }
            updateVisuals(dt: dt)
            if isNetClient {
                clientSendInput(dt: dt)
                clientSmooth(dt: dt)
            } else if isNetHost {
                hostBroadcast(dt)
            }
        }
        updateHUD(dt: dt)
        return buildFrame(aspect: aspect)
    }

    var zoomFactor: Float {
        guard zoomLevel > 0, zoomLevel <= activeSpec.zoom.count else { return 1 }
        return activeSpec.zoom[zoomLevel - 1]
    }

    /// Touch auto fire: true when the crosshair rests on a visible enemy.
    private func aimAssistTarget() -> Bool {
        #if os(iOS)
        guard !dead, activeSpec.category != .grenade, activeSpec.category != .objective else { return false }
        let eye = body.eyePosition
        let dir = MathX.forward(yaw: yaw, pitch: pitch)
        let wall = VoxelRaycast.first(origin: eye, direction: dir, maxDistance: 120) { x, y, z in self.world.block(x, y, z).info.opaque }
        let limit = wall?.distance ?? 120
        for (i, b) in bots.enumerated() where b.alive && hostile(.player, .bot(i)) {
            if let hit = SoldierShape.intersect(position: b.body.position, yaw: b.yaw, crouch: b.body.crouchBlend, origin: eye, direction: dir), hit.distance < limit {
                return true
            }
        }
        for d in dummies where d.alive {
            if let hit = d.intersect(origin: eye, direction: dir), hit.distance < limit { return true }
        }
        #endif
        return false
    }

    // MARK: Simulation

    func tick(_ dt: Float) {
        time += dt
        // Death timers run on the simulation clock: respawns must not wait for frames to be drawn.
        for i in bots.indices where !bots[i].alive { bots[i].deathTimer += dt }
        for i in hostages.indices where !hostages[i].alive { hostages[i].deathTimer += dt }
        updateWorldEntities(dt)
        if isAimLab { updateAimLab(dt) }
        if !isNetClient {
            if hasMatch { updateMatch(dt) }
            if !bots.isEmpty { updateBots(dt) }
            if !hostages.isEmpty { updateHostages(dt) }
        }
        mission?.tick(dt, in: self)
        updateGuides(dt)
        handleRadio()
        if pendingPressed.contains(.spray) && !dead { placeSpray() }
        spawnProtection = max(0, spawnProtection - dt)
        if dead {
            updateDeath(dt)
            return
        }
        if isEditing {
            updateEditor(dt)
            return
        }
        let spec = activeSpec
        var maxSpeed = spec.speed
        if zoomLevel > 0 && spec.category == .sniper { maxSpeed *= 0.7 }
        let busy = plantProgress > 0 || defuseProgress > 0
        let canMove = !frozen && !busy && !matchOver
        let intent = MoveIntent(forward: canMove ? moveInput.y : 0, strafe: canMove ? moveInput.x : 0,
                                jump: canMove && heldActions.contains(.jump), crouch: heldActions.contains(.crouch) || defuseProgress > 0,
                                walk: heldActions.contains(.walk), yaw: yaw)
        let wasOnGround = body.onGround
        let events = body.step(intent: intent, maxSpeed: maxSpeed, dt: dt, world: world)
        if events.landed {
            if events.landingSpeed > 13 {
                damagePlayer((events.landingSpeed - 13) * 9, from: nil)
            }
            if events.landingSpeed > 5 {
                movementSound(.land, at: body.position, volume: min(1, events.landingSpeed / 14), from: .player)
                viewKick = max(viewKick, min(0.6, events.landingSpeed / 25))
            }
        }
        if events.jumped {
            movementSound(.jump, at: body.position, volume: 0.65, from: .player)
            emit(.jumped)
        }
        if !wasOnGround && body.crouched && body.position.y > previousEye.y - body.eyeHeight + 0.9 { emit(.crouchJumped) }
        if body.climbing && !wasClimbing { emit(.climbed) }
        wasClimbing = body.climbing
        let speed = body.horizontalSpeed
        if body.onGround && speed > 3.3 && !intent.walk && !body.crouched {
            stepDistance += events.stepDistance
            if stepDistance > 2.2 {
                stepDistance = 0
                playFootstep()
            }
        }
        bobPhase += speed * dt * 1.55

        if !frozen || mode == .freeTraining {
            handleInventoryActions()
            if !handleObjective(dt) { handleWeapon(dt) }
        } else {
            handleInventoryActions()
        }
        updateTimers(dt)
        collectPickups()
    }

    private func updateDeath(_ dt: Float) {
        if config.spectator { updateSpectatorCamera(); return }
        if isNetClient { return }
        if mode == .freeTraining || mode == .aimLab {
            respawnTimer -= dt
            if respawnTimer <= 0 { spawn() }
            return
        }
        if mode.respawnsInMatch {
            respawnTimer -= dt
            if respawnTimer <= 0 && !matchOver { spawn() }
            return
        }
        // Round modes: watch a living teammate; fire switches to the next one.
        let mates = bots.indices.filter { bots[$0].alive && bots[$0].team == playerTeam }
        if clock - deathTime > 2.5 {
            if spectating == nil || !(mates.contains(spectating ?? -1)) || pendingPressed.contains(.fire) {
                if let current = spectating, let i = mates.firstIndex(of: current), pendingPressed.contains(.fire) {
                    spectating = mates[(i + 1) % mates.count]
                } else {
                    spectating = mates.first
                }
            }
        }
    }

    private func playFootstep() {
        let below = world.block(Int(floor(body.position.x)), Int(floor(body.position.y - 0.1)), Int(floor(body.position.z)))
        movementSound(footstepSound(for: below), at: body.position, volume: 0.85, from: .player)
    }

    var listeningPosition: Vec3 {
        if dead, let index = spectating, bots.indices.contains(index) { return bots[index].eye }
        return body.eyePosition
    }

    func movementSound(_ sound: SoundID, at position: Vec3, volume: Float, from source: Combatant) {
        let radius: Float = sound == .land ? 22 : (sound == .jump ? 14 : 18)
        if source == .player || simd_distance(position, listeningPosition) < radius {
            audio.play(sound, at: source == .player ? nil : position, volume: volume)
        }
        noise(at: position, radius: radius, from: source, kind: .step)
        let soldier: Int
        switch source {
        case .player: soldier = -1
        case .bot(let index): soldier = index
        }
        netEvent(.movement(sound: sound.rawValue, soldier: soldier, team: team(of: source),
                           x: position.x, y: position.y, z: position.z, volume: volume, radius: radius))
    }

    func footstepSound(for block: Block) -> SoundID {
        switch block.info.material {
        case .sand, .foliage, .cloth: .footSand
        case .wood: .footWood
        case .metal: .footMetal
        default: .footStone
        }
    }

    private func updateTimers(_ dt: Float) {
        let spec = activeSpec
        fireCooldown = max(0, fireCooldown - dt)
        drawTimer = max(0, drawTimer - dt)
        inspectTimer = max(0, inspectTimer - dt)
        knifeTimer = max(0, knifeTimer - dt)
        throwTimer = max(0, throwTimer - dt)
        silencerTimer = max(0, silencerTimer - dt)
        timeSinceShot += dt
        if timeSinceShot > spec.fireInterval * 1.2 {
            if burstShots >= 5 {
                emit(.recoilBurst(hits: burstHits, shots: burstShots))
            }
            burstShots = 0
            burstHits = 0
            recoilShots = max(0, recoilShots - spec.recoilRecovery * dt)
        }
        if boltTimer > 0 {
            boltTimer -= dt
            if boltTimer <= 0 { audio.play(.bolt, volume: 0.6) }
        }
        if reloadTimer > 0 {
            reloadTimer -= dt
            let progress = 1 - reloadTimer / spec.reloadTime
            if reloadSoundStage == 0 && progress > 0.55 {
                reloadSoundStage = 1
                audio.play(.magIn, volume: 0.7)
            }
            if reloadTimer <= 0 { finishReload() }
        }
        if damageAngleTimer > 0 {
            damageAngleTimer -= dt
            if damageAngleTimer <= 0 { damageAngle = nil }
        }
    }

    private func updateWorldEntities(_ dt: Float) {
        let eye = body.eyePosition
        for i in dummies.indices { dummies[i].update(dt: dt, facing: eye) }
        if !isNetClient { updateProjectiles(dt) }
        for i in smokes.indices { smokes[i].age += dt }
        smokes.removeAll { !$0.alive }
        updateFires(dt)
        if !isNetClient { updateDecoys(dt) }
        for i in pickups.indices { pickups[i].step(dt: dt, world: world) }
        flashBlind = max(0, flashBlind - dt)
        damageFlash = max(0, damageFlash - dt * 1.6)
        shake = max(0, shake - dt * 2.5)
        updateHeartbeat(dt)
        let now = clock
        chat.removeAll { now - $0.time > 8 }
        moneyPopups.removeAll { now - $0.time > 2.2 }
    }

    // MARK: Player damage

    /// Damage that ignores armour: falls, explosions already reduced, the bomb.
    func damagePlayer(_ amount: Float, from source: Vec3?, attacker: Combatant? = nil, weapon: WeaponID = .knife, headshot: Bool = false, wallbang: Bool = false) {
        guard !dead, amount > 0, spawnProtection <= 0, !matchOver else { return }
        let dealt = min(health, amount)
        health -= amount
        damageFlash = min(1, 0.35 + amount / 50)
        shake = max(shake, min(1, amount / 40))
        audio.play(.hurt, volume: min(1, 0.4 + amount / 60))
        if let attacker { playerDamageFrom[attacker, default: 0] += dealt }
        if let source {
            let d = source - body.eyePosition
            let angle = atan2(d.x, -d.z) - yaw
            damageAngle = Double(angle)
            damageAngleTimer = 1.2
        }
        #if os(iOS)
        Haptics.tap(.heavy)
        #endif
        if health <= 0 {
            health = 0
            playerDied(attacker: attacker, weapon: source == nil && attacker == nil ? .knife : weapon, headshot: headshot, wallbang: wallbang)
        }
    }

    func playerDied(attacker: Combatant?, weapon: WeaponID, headshot: Bool, wallbang: Bool) {
        dead = true
        deathTime = clock
        killedBy = attacker
        killCam = nil
        if case .bot(let i)? = attacker, bots.indices.contains(i) {
            killCam = KillCamInfo(name: bots[i].name, weapon: weapon, health: max(1, Int(bots[i].health.rounded())), headshot: headshot,
                                  distance: Int(simd_distance(bots[i].body.position, body.position).rounded()))
        }
        respawnTimer = hasMatch ? MatchRules.respawnDelay : 3
        zoomLevel = 0
        pinPulled = false
        plantProgress = 0
        defuseProgress = 0
        buyOpen = false
        playerLine.deaths += 1
        emit(.death)
        if hasBomb { dropBomb(from: body.position + Vec3(0, 0.6, 0)) }
        if isRoundBased {
            for s in [1, 2] {
                if let item = slots[s], s == 1 || slots[1] == nil {
                    pickups.append(Pickup(weapon: item.weapon, clip: item.clip, reserve: item.reserve, silenced: item.silenced,
                                          position: body.position + Vec3(0, 0.8, 0), velocity: Vec3(rng.range(-1, 1), 2, rng.range(-1, 1)), yaw: yaw))
                    break
                }
            }
            slots = [3: InventoryItem(.knife)]
            grenades = [:]
            armor = 0
            helmet = false
            defuseKit = false
            hasNightVision = false
            nightVisionOn = false
        }
        let killerName = attacker.map(name(of:)) ?? ""
        addKill(killer: killerName, victim: settings.playerName, weapon: weapon, headshot: headshot, wallbang: wallbang, playerKill: true)
        if let attacker { creditKill(attacker: attacker, victimTeam: playerTeam, weapon: weapon, headshot: headshot) }
        creditAssists(victimDamage: playerDamageFrom, killer: attacker, victimTeam: playerTeam)
    }

    func addKill(killer: String, victim: String, weapon: WeaponID, headshot: Bool, wallbang: Bool, playerKill: Bool) {
        netEvent(.kill(killer: killer, victim: victim, weapon: weapon.rawValue, headshot: headshot, wallbang: wallbang))
        killFeed.append(KillFeedEntry(killer: killer, victim: victim, weapon: weapon, headshot: headshot, wallbang: wallbang, playerKill: playerKill, time: clock))
        if killFeed.count > 5 { killFeed.removeFirst() }
    }

    /// The killer's eye while the kill-cam runs, nil once it is over or when a bot was not the killer.
    var killCamTarget: Vec3? {
        guard dead, killCam != nil, clock - deathTime < Self.killCamTime, case .bot(let i)? = killedBy, bots.indices.contains(i) else { return nil }
        return bots[i].eye
    }

    func name(of c: Combatant) -> String {
        switch c {
        case .player: settings.playerName
        case .bot(let i): bots.indices.contains(i) ? bots[i].name : "?"
        }
    }

    /// Whether two combatants fight each other: different teams, or anyone else in free for all.
    func hostile(_ a: Combatant, _ b: Combatant) -> Bool {
        guard a != b else { return false }
        return mode == .freeForAll || team(of: a) != team(of: b)
    }

    /// Whether a can damage b: enemies always, teammates too when friendly fire is on.
    func canHurt(_ a: Combatant, _ b: Combatant) -> Bool {
        hostile(a, b) || (a != b && settings.friendlyFire && hasMatch && mode.hasTeams)
    }

    /// Damage scale of a hit: friendly fire bites at half strength.
    func hurtScale(_ a: Combatant, _ b: Combatant) -> Float {
        hostile(a, b) || a == b ? 1 : MatchRules.friendlyFireScale
    }

    func team(of c: Combatant) -> Team {
        switch c {
        case .player: playerTeam
        case .bot(let i): bots.indices.contains(i) ? bots[i].team : .terrorist
        }
    }

    func position(of c: Combatant) -> Vec3 {
        switch c {
        case .player: body.position
        case .bot(let i): bots.indices.contains(i) ? bots[i].body.position : .zero
        }
    }

    func velocity(of c: Combatant) -> Vec3 {
        switch c {
        case .player: body.velocity
        case .bot(let i): bots.indices.contains(i) ? bots[i].body.velocity : .zero
        }
    }

    func isAlive(_ c: Combatant) -> Bool {
        switch c {
        case .player: !dead
        case .bot(let i): bots.indices.contains(i) && bots[i].alive
        }
    }

    // MARK: Frame building

    private func updateVisuals(dt: Float) {
        effects.update(dt: dt, world: world)
        muzzleFlash = max(0, muzzleFlash - dt * 22)
        viewKick = MathX.damp(viewKick, 0, rate: 12, dt: dt)
        hitMarkerTimer = max(0, hitMarkerTimer - dt * 3.5)
        killMarkerTimer = max(0, killMarkerTimer - dt * 2.2)
        let target = activeSpec.recoil(after: recoilShots)
        punch = Vec2(MathX.damp(punch.x, target.x, rate: 24, dt: dt), MathX.damp(punch.y, target.y, rate: 24, dt: dt))
        sway = Vec2(MathX.damp(sway.x, -lastLook.x * 1.5, rate: 8, dt: dt), MathX.damp(sway.y, -lastLook.y * 1.5, rate: 8, dt: dt))
        for i in bots.indices {
            bots[i].muzzleFlash = max(0, bots[i].muzzleFlash - dt * 20)
            bots[i].hitFlash = max(0, bots[i].hitFlash - dt * 4)
            bots[i].walkPhase += bots[i].body.horizontalSpeed * dt * 2.2
        }
        for i in hostages.indices {
            hostages[i].hitFlash = max(0, hostages[i].hitFlash - dt * 4)
            hostages[i].walkPhase += hostages[i].body.horizontalSpeed * dt * 2.2
        }
    }

    private func buildFrame(aspect: Float) -> FrameData {
        var frame = FrameData()
        frame.world = world
        frame.time = time
        frame.viewDistance = Float(settings.effectiveViewDistance)
        frame.aoStrength = settings.effectiveShadows ? 1 : 0.35
        frame.directional = settings.effectiveShadows ? 1 : 0.5
        frame.nightVision = nightVisionOn ? 1 : 0
        let alpha = MathX.clamp(accumulator / Self.tick, 0, 1)
        let eye = previousEye + (body.eyePosition - previousEye) * alpha
        var camera = CameraState()
        camera.position = eye
        let shakeX = shake > 0 ? sin(time * 53) * shake * 0.012 : 0
        let shakeY = shake > 0 ? cos(time * 47) * shake * 0.012 : 0
        camera.yaw = yaw + punch.x + shakeX
        camera.pitch = MathX.clamp(pitch + punch.y + shakeY, -1.55, 1.55)
        var watched: Int?
        if dead {
            if let s = spectating, bots.indices.contains(s), bots[s].alive {
                watched = s
                let b = bots[s]
                let back = MathX.forward(yaw: b.yaw, pitch: max(-0.3, b.pitch - 0.25))
                var p = b.eye - back * 2.6 + Vec3(0, 0.4, 0)
                if let hit = VoxelRaycast.first(origin: b.eye, direction: p - b.eye, maxDistance: simd_distance(p, b.eye), isSolid: { x, y, z in self.world.isSolid(x, y, z) }) {
                    p = b.eye + simd_normalize(p - b.eye) * max(0.3, hit.distance - 0.3)
                }
                camera.position = p
                camera.yaw = b.yaw
                camera.pitch = max(-0.3, b.pitch - 0.25)
            } else if let target = killCamTarget {
                // Kill-cam: from where the player fell, turn to the killer and zoom in a little.
                let t = Float(min(1, (clock - deathTime) / 0.6))
                let ease = t * t * (3 - 2 * t)
                let from = eye - Vec3(0, 0.5, 0)
                let d = target - from
                let lookYaw = atan2(d.x, -d.z)
                let lookPitch = atan2(d.y, simd_length(Vec2(d.x, d.z)))
                camera.position = from
                let turn: Float = wrapAngle(lookYaw - yaw)
                camera.yaw = yaw + turn * ease
                camera.pitch = pitch + (lookPitch - pitch) * ease
                let near: Float = min(1, simd_length(d) / 12)
                killCamZoom = 1 - 0.45 * ease * near
            } else {
                camera.position = eye - Vec3(0, 1.1, 0)
                camera.roll = 0.5
            }
        }
        let horizontal = Float(settings.fieldOfView) * .pi / 180
        let killZoom: Float = dead && killCamTarget != nil ? killCamZoom : 1
        let baseFov: Float = 2 * atan(tan(horizontal / 2) * 0.75)
        camera.fovY = baseFov * zoomFactor * killZoom
        viewFovY = camera.fovY
        frame.camera = camera
        audio.updateListener(position: camera.position, forward: MathX.forward(yaw: camera.yaw, pitch: camera.pitch))
        if !worldReady { return frame }

        let colorblind = settings.colorblindTeams
        for d in dummies {
            frame.opaque.append(contentsOf: d.instances(light: world.brightness(at: d.position + Vec3(0, 1, 0)), colorblind: colorblind))
        }
        for (i, b) in bots.enumerated() where (b.alive || b.deathTimer < 6) && i != watched {
            var look = b.look()
            if mode.hasTeams && b.team == playerTeam && !isNetClient { look.style = Progression.shared.selectedStyle }
            frame.opaque.append(contentsOf: SoldierRenderer.instances(look, light: world.brightness(at: b.body.position + Vec3(0, 1, 0)), colorblind: colorblind))
        }
        for h in hostages where !h.rescued && (h.alive || h.deathTimer < 6) {
            frame.opaque.append(contentsOf: SoldierRenderer.instances(h.look, light: world.brightness(at: h.body.position + Vec3(0, 1, 0)), colorblind: colorblind))
        }
        appendBomb(to: &frame)
        if mode == .captureTheFlag { appendFlags(to: &frame, time: time) }
        if mode == .escort { appendVIPMarker(to: &frame, time: time) }
        if isEditing { appendEditorMarkers(to: &frame, time: time) }
        if settings.weatherEffects && !settings.batterySaver { appendWeather(to: &frame, time: time) }
        for p in projectiles { frame.opaque.append(contentsOf: p.instances(light: world.brightness(at: p.position))) }
        for p in pickups { frame.opaque.append(contentsOf: p.instances(light: world.brightness(at: p.position + Vec3(0, 0.3, 0)), time: time)) }
        for spray in sprays { frame.translucent.append(contentsOf: spray.instances()) }
        for t in targets where t.alive {
            let s = t.currentSize
            let pulse = 1 + sin(Float(clock) * 9) * 0.04
            frame.opaque.append(CubeInstance(model: .translation(t.position) * .rotationY(t.age * 0.6) * .scale(Vec3(repeating: s * pulse)),
                                             color: Vec4(1, 1, 1, 1), light: 1.1, texture: .target))
            frame.translucent.append(.box(center: t.position, size: Vec3(repeating: s * 1.18), color: Vec4(1, 0.35, 0.25, 0.18), emissive: true))
        }
        for smoke in smokes {
            let o = smoke.opacity
            for (i, c) in smoke.cells.enumerated() {
                let wobble = Vec3(sin(time * 0.7 + Float(i)) * 0.15, sin(time * 0.5 + Float(i) * 1.3) * 0.12, cos(time * 0.6 + Float(i)) * 0.15)
                let size = 1.25 + sin(Float(i) * 2.1) * 0.2
                let light = world.brightness(at: c)
                frame.translucent.append(CubeInstance(model: .translation(c + wobble) * .rotationY(Float(i) + time * 0.05) * .scale(Vec3(repeating: size)),
                                                      color: Vec4(0.62, 0.63, 0.66, 0.42 * o), light: light))
            }
        }
        for fire in fires {
            let glow = fire.intensity
            for (i, c) in fire.cells.enumerated() {
                let flicker = 0.75 + 0.25 * sin(time * 11 + Float(i) * 1.7)
                let height = (0.35 + 0.3 * sin(time * 7 + Float(i) * 2.3)) * glow
                frame.translucent.append(.box(center: c + Vec3(0, height / 2, 0), size: Vec3(0.9, height, 0.9),
                                              color: Vec4(1, 0.42 * flicker + 0.1, 0.08, 0.5 * glow), emissive: true))
            }
        }
        for d in decoys {
            frame.opaque.append(contentsOf: GrenadeProjectile(kind: .decoy, position: d.position, velocity: .zero, fuse: 0)
                .instances(light: world.brightness(at: d.position)))
        }
        if pinPulled && settings.grenadeTrajectory && mode == .freeTraining {
            for p in trajectoryPreview() {
                frame.translucent.append(.box(center: p, size: Vec3(repeating: 0.06), color: Vec4(1, 0.8, 0.3, 0.8), emissive: true))
            }
        }
        mission?.appendMarkers(to: &frame, time: time)
        effects.instances(world: world, time: time, opaque: &frame.opaque, translucent: &frame.translucent)
        if !dead {
            frame.viewModel = isEditing ? [] : viewModelInstances()
        }
        return frame
    }

    /// Snow on the frozen station and dust over the desert, around the camera only.
    /// Each flake is placed from its index and the time, so nothing is stored or simulated.
    private func appendWeather(to frame: inout FrameData, time: Float) {
        let snow: Bool
        switch config.map {
        case .frostbyteStation: snow = true
        case .sandstoneCitadel: snow = false
        default: return
        }
        let eye = body.eyePosition
        let span: Float = 24, height: Float = 14
        let count = snow ? 420 : 110
        for i in 0..<count {
            let fx = Hash.unit(i, 1, seed: 31), fz = Hash.unit(i, 2, seed: 31), fy = Hash.unit(i, 3, seed: 31)
            let fall = snow ? 1.6 + fx * 0.8 : 0.15
            var y = fy * height - (time * fall).truncatingRemainder(dividingBy: height)
            if y < 0 { y += height }
            let drift = snow ? sin(time * 0.8 + Float(i)) * 0.4 : time * (0.9 + fz * 0.6)
            // Flakes repeat every `span` blocks in the world; each is drawn in the copy nearest the camera.
            func wrap(_ base: Float, around c: Float) -> Float {
                var d = (base - c + span / 2).truncatingRemainder(dividingBy: span)
                if d < 0 { d += span }
                return c + d - span / 2
            }
            let q = Vec3(wrap(fx * span * 7 + drift, around: eye.x), eye.y - 4 + y, wrap(fz * span * 7 + drift * 0.3, around: eye.z))
            guard !world.isSolid(Int(floor(q.x)), Int(floor(q.y)), Int(floor(q.z))) else { continue }
            let size: Float = snow ? 0.09 : 0.045
            let color = snow ? Vec4(0.95, 0.97, 1, 0.85) : Vec4(0.9, 0.78, 0.55, 0.45)
            frame.translucent.append(.box(center: q, size: Vec3(repeating: size), color: color, emissive: false))
        }
    }

    /// Each flag on its pole, on the carrier's back, or lying where it fell, with a pad marking each base.
    private func appendFlags(to frame: inout FrameData, time: Float) {
        for team in [Team.terrorist, .counterTerrorist] {
            let colorblind = settings.colorblindTeams
            let color = team == .terrorist ? (colorblind ? Vec3(0.95, 0.65, 0.15) : Vec3(0.85, 0.25, 0.15))
                                           : (colorblind ? Vec3(0.2, 0.45, 0.95) : Vec3(0.2, 0.42, 0.9))
            let linear = Vec4(ColorSpace.linear(color), 1)
            let base = flagBase(team)
            frame.translucent.append(.box(center: base + Vec3(0, 0.03, 0), size: Vec3(2.4, 0.06, 2.4), color: Vec4(linear.x, linear.y, linear.z, 0.35), emissive: true))
            var foot = flagPosition(team)
            var lean: Float = 0
            switch flags[team] ?? .atBase {
            case .carried(.player): continue
            case .carried(let c):
                let yaw: Float = if case .bot(let i) = c, bots.indices.contains(i) { bots[i].yaw } else { 0 }
                foot += Vec3(-sin(yaw), 0.9, cos(yaw)) * 0.3
                lean = 0.25
            case .dropped: lean = 1.2
            case .atBase: break
            }
            let light = world.brightness(at: foot + Vec3(0, 1, 0))
            let pole = Mat4.translation(foot) * .rotationZ(lean)
            frame.opaque.append(CubeInstance(model: pole * .translation(Vec3(0, 1.1, 0)) * .scale(Vec3(0.07, 2.2, 0.07)),
                                             color: Vec4(0.85, 0.85, 0.82, 1), light: light))
            let wave = sin(time * 4 + (team == .terrorist ? 0 : 1.5)) * 0.12
            frame.opaque.append(CubeInstance(model: pole * .translation(Vec3(0.38, 1.95, 0)) * .rotationY(wave) * .scale(Vec3(0.7, 0.45, 0.05)),
                                             color: linear, light: light))
        }
    }

    private func appendBomb(to frame: inout FrameData) {
        var position: Vec3?
        var planted = false
        switch bomb {
        case .dropped(let p): position = p
        case .planted(_, let p): position = p; planted = true
        case .defused(let p): position = p
        default: break
        }
        guard let p = position else { return }
        let light = world.brightness(at: p + Vec3(0, 0.3, 0))
        let base = Mat4.translation(p + Vec3(0, 0.05, 0)) * .rotationY(0.4) * .scale(Vec3(repeating: 1.8))
        for b in WeaponModel.boxes(for: .c4) {
            frame.opaque.append(CubeInstance(model: base * b.transform, color: Vec4(ColorSpace.linear(b.color), 1), light: light))
        }
        if planted {
            let blink = bombBeepTimer < 0.08
            frame.opaque.append(CubeInstance(model: base * .translation(Vec3(0, 0.1, 0.03)) * .scale(Vec3(repeating: 0.025)),
                                             color: blink ? Vec4(1, 0.15, 0.1, 1) : Vec4(0.3, 0.05, 0.05, 1), emissive: blink))
        }
    }

    // MARK: HUD

    /// The places the compass names: bomb sites in bomb modes, the hill, and both flags.
    func compassMarks() -> [CompassMark] {
        func bearing(_ p: Vec3) -> Float { let d = p - body.position; return atan2(d.x, -d.z) }
        var marks: [CompassMark] = []
        if mode.hasBomb {
            for site in world.sites { marks.append(CompassMark(label: site.label, bearing: bearing(site.center), kind: .site)) }
        }
        if mode == .kingOfTheHill {
            marks.append(CompassMark(label: activeHill.label, bearing: bearing(activeHill.center), kind: .hill))
        }
        if mode == .captureTheFlag {
            for team in [playerTeam, playerTeam.opposite] {
                if case .carried(.player)? = flags[team] { continue }
                marks.append(CompassMark(label: "", bearing: bearing(flagPosition(team)), kind: team == playerTeam ? .ourFlag : .theirFlag))
            }
        }
        return marks
    }

    /// A solid block within twelve blocks over the head: the player is indoors.
    func isUnderRoof() -> Bool {
        let eye = body.eyePosition
        let x = Int(floor(eye.x)), z = Int(floor(eye.z)), y0 = Int(floor(eye.y)) + 1
        return (y0..<(y0 + 12)).contains { world.isSolid(x, $0, z) }
    }

    /// Whether the block straight ahead is bright enough to wash out a light crosshair.
    func aimIsOnBright() -> Bool {
        var bright = false
        VoxelRaycast.traverse(origin: body.eyePosition, direction: MathX.forward(yaw: yaw, pitch: pitch), maxDistance: 90, isSolid: { x, y, z in
            world.isSolid(x, y, z)
        }, visit: { hit in
            let c = world.block(at: hit.block).info.particleColor
            bright = simd_dot(c, Vec3(0.299, 0.587, 0.114)) > 0.7
            return false
        })
        return bright
    }

    func updateHUD(dt: Float) {
        aimCheckTimer -= dt
        if aimCheckTimer <= 0 {
            aimCheckTimer = 0.1
            hud.set(\.aimOnBright, settings.adaptiveCrosshair && aimIsOnBright())
            audio.setIndoors(isUnderRoof())
            hud.set(\.compassMarks, settings.showCompass && hasMatch ? compassMarks() : [])
        }
        hud.set(\.health, Int(ceil(health)))
        hud.set(\.armor, Int(armor))
        hud.set(\.helmet, helmet)
        hud.set(\.money, money)
        let weapon = activeWeapon
        hud.set(\.weapon, weapon)
        if currentSlot == 4 {
            hud.set(\.clip, grenades[currentGrenade] ?? 0)
            hud.set(\.reserve, 0)
        } else {
            hud.set(\.clip, slots[currentSlot]?.clip ?? 0)
            hud.set(\.reserve, slots[currentSlot]?.reserve ?? 0)
        }
        hud.set(\.reloading, reloadTimer > 0)
        hud.set(\.reloadProgress, reloadTimer > 0 ? (Double(1 - reloadTimer / activeSpec.reloadTime) * 20).rounded() / 20 : 0)
        // The spread cone as a share of half the screen height.
        hud.set(\.spread, (Double(tan(currentInaccuracy()) / tan(viewFovY / 2)) * 400).rounded() / 400)
        hud.set(\.hitMarker, settings.showHitMarker ? (Double(hitMarkerTimer) * 10).rounded() / 10 : 0)
        hud.set(\.headshotMarker, headshotMarker)
        hud.set(\.killMarker, settings.showHitMarker ? (Double(killMarkerTimer) * 10).rounded() / 10 : 0)
        hud.set(\.scoped, zoomLevel > 0 && activeSpec.category == .sniper)
        let blind = settings.reduceFlashes ? min(0.7, flashBlind / 2) : min(1, flashBlind / 1.6)
        hud.set(\.flash, (Double(blind) * 30).rounded() / 30)
        hud.set(\.damageFlash, (Double(damageFlash) * 20).rounded() / 20)
        hud.set(\.damageAngle, damageAngle.map { ($0 * 20).rounded() / 20 })
        hud.set(\.soundCues, currentSoundCues())
        hud.set(\.nightVision, nightVisionOn)
        hud.set(\.dead, dead)
        hud.set(\.guideKey, guide?.key)
        hud.set(\.killCam, dead && spectating == nil && killCamTarget != nil ? killCam : nil)
        hud.set(\.streak, settings.showStreaks ? streakBanner.flatMap { clock - $0.time < 1.9 ? $0 : nil } : nil)
        hud.set(\.lowHealth, settings.lowHealthWarning && !dead && !config.spectator && health > 0 && health <= Self.lowHealth)
        hud.set(\.respawnIn, mode.respawns ? Int(ceil(respawnTimer)) : -1)
        let watched = dead ? spectating.flatMap { bots.indices.contains($0) ? bots[$0] : nil } : nil
        let viewPosition = watched?.body.position ?? body.position
        let viewYaw = watched?.yaw ?? yaw
        hud.set(\.zoneKey, world.zone(at: viewPosition)?.key ?? "")
        hud.set(\.playerX, (viewPosition.x * 4).rounded() / 4)
        hud.set(\.playerZ, (viewPosition.z * 4).rounded() / 4)
        hud.set(\.playerYaw, (viewYaw * 50).rounded() / 50)
        var slotList: [WeaponSlotInfo] = []
        for s in [1, 2, 3] {
            if let item = slots[s] { slotList.append(WeaponSlotInfo(slot: s, index: 0, weapon: item.weapon, selected: currentSlot == s, count: 0)) }
        }
        for (i, g) in WeaponID.grenadeOrder.enumerated() {
            if let c = grenades[g], c > 0 { slotList.append(WeaponSlotInfo(slot: 4, index: i, weapon: g, selected: currentSlot == 4 && currentGrenade == g, count: c)) }
        }
        if hasBomb { slotList.append(WeaponSlotInfo(slot: 5, index: 0, weapon: .c4, selected: currentSlot == 5, count: 0)) }
        hud.set(\.slots, slotList)
        hud.set(\.spectating, watched?.name)
        hud.set(\.radioMenu, radioMenu)
        hud.set(\.actionProgress, plantProgress > 0 ? Double(plantProgress / MatchRules.plantTime) : (defuseProgress > 0 ? Double(defuseProgress / (defuseKit ? MatchRules.defuseKitTime : MatchRules.defuseTime)) : 0))
        hud.set(\.actionIsDefuse, defuseProgress > 0)
        let now = clock
        killFeed.removeAll { now - $0.time > 6 }
        damageFeed.removeAll { now - $0.time > 1.4 }
        hud.set(\.killFeed, killFeed)
        hud.set(\.damageFeed, damageFeed)
        hud.set(\.chat, chat)
        hud.set(\.moneyPopups, moneyPopups)

        // Text and lists that are costly to rebuild change slowly: ten times a second is enough.
        hudTimer += dt
        guard hudTimer > 0.1 else { return }
        hudTimer = 0
        if let mission { hud.set(\.missionStatus, mission.status) }
        hud.set(\.hint, interactionHint())
        if buyOpen {
            var issues: [String: String] = [:]
            for id in WeaponID.allCases { issues[id.rawValue] = purchaseIssue(id) }
            for item in Equipment.allCases { issues[item.rawValue] = purchaseIssue(item) }
            hud.set(\.purchaseIssues, issues)
        }
        if isAimLab {
            hud.set(\.aimScore, aimScore)
            hud.set(\.aimTimeLeft, Int(ceil(aimTimeLeft)))
            hud.set(\.aimHits, aimHits)
            hud.set(\.aimShots, aimShots)
            hud.set(\.aimCountdown, aimPhase == .countdown ? Int(ceil(aimCountdown)) : 0)
            hud.set(\.timerText, Self.format(seconds: Int(ceil(aimTimeLeft))))
        } else if hasMatch {
            updateMatchHUD()
        } else {
            hud.set(\.timerText, Self.format(seconds: Int(time)))
        }
        var blips: [RadarBlip] = dummies.filter(\.alive).map { RadarBlip(x: $0.position.x, z: $0.position.z, terrorist: $0.isTerrorist, bomb: false) }
        for (i, b) in bots.enumerated() where b.alive {
            let friendly = !hostile(.player, .bot(i))
            if friendly || now - (spotted[i] ?? -100) < 2 {
                blips.append(RadarBlip(x: b.body.position.x, z: b.body.position.z, terrorist: b.team == .terrorist, bomb: b.hasBomb && friendly, teammate: friendly, height: b.body.position.y - viewPosition.y))
            }
        }
        if mode == .captureTheFlag {
            for team in [Team.terrorist, .counterTerrorist] {
                let p = flagPosition(team)
                blips.append(RadarBlip(x: p.x, z: p.z, terrorist: team == .terrorist, bomb: false, flag: true))
            }
        }
        for d in decoys where hostile(d.owner, .player) && d.age - d.lastShot < 1.2 {
            blips.append(RadarBlip(x: d.position.x, z: d.position.z, terrorist: team(of: d.owner) == .terrorist, bomb: false))
        }
        if playerTeam == .terrorist || bomb.isPlanted {
            switch bomb {
            case .dropped(let p), .planted(_, let p): blips.append(RadarBlip(x: p.x, z: p.z, terrorist: true, bomb: true))
            default: break
            }
        }
        hud.set(\.radarBlips, blips)
    }

    static func format(seconds: Int) -> String {
        let s = max(0, seconds)
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    private func interactionHint() -> String? {
        if dead { return nil }
        if let p = nearestPickup(), slots[p.weapon.spec.category.slot] != nil {
            return L10n.format("hud.swap", p.weapon.spec.displayName)
        }
        if hasBomb, siteIndex(at: body.position) != nil, !frozen {
            return L10n.string("hud.plantHint")
        }
        if playerTeam == .counterTerrorist, case .planted(_, let p) = bomb, simd_distance(p, body.position) < 1.8 {
            return L10n.string(defuseKit ? "hud.defuseKitHint" : "hud.defuseHint")
        }
        if playerTeam == .counterTerrorist, let i = nearestHostage(), hostages[i].leader != .player {
            return L10n.string("hud.hostageHint")
        }
        return mission?.hint
    }
}
