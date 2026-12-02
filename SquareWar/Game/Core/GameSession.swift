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

/// A running match: player, weapons, training targets, effects and the fixed 64 Hz simulation.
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

    // Inventory: 1 primary, 2 pistol, 3 knife; grenades separately.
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

    // Feel
    var punch = Vec2.zero
    var shake: Float = 0
    var flashBlind: Float = 0
    var damageFlash: Float = 0
    var stepDistance: Float = 0
    var bobPhase: Float = 0
    var sway = Vec2.zero
    var lastLook = Vec2.zero
    var hitMarkerTimer: Float = 0
    var headshotMarker = false
    var damageAngle: Double?
    var damageAngleTimer: Float = 0

    // World
    var dummies: [Dummy] = []
    var projectiles: [GrenadeProjectile] = []
    var smokes: [SmokeCloud] = []
    var pickups: [Pickup] = []
    var effects = EffectsSystem()
    var targets: [AimTarget] = []
    var rng = SeededRandom(seed: UInt64(Date().timeIntervalSince1970))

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
    var hudTimer: Float = 0
    var finishedSaved = false
    var onExit: (() -> Void)?

    static let tick: Float = 1 / GameConstants.tickRate

    var activeWeapon: WeaponID {
        if currentSlot == 4 { return currentGrenade }
        return slots[currentSlot]?.weapon ?? .knife
    }

    var activeSpec: WeaponSpec { activeWeapon.spec }

    var isAimLab: Bool { config.mode == .aimLab }

    init(config: GameConfig, world: World) {
        self.config = config
        self.world = world
        radar = RadarMap(world: world)
        effects.quality = settings.particleQuality.multiplier
        effects.maxParticles = Int(1500 * settings.particleQuality.multiplier)
        if !isAimLab {
            dummies = world.dummySpots.enumerated().map { Dummy(spot: $1, index: $0) }
        }
        hud.infiniteMoney = true
        spawn()
        input.onPause = { [weak self] in self?.togglePause() }
        input.onBuyToggle = { [weak self] in self?.toggleBuy() }
    }

    // MARK: Lifecycle

    func spawn() {
        let spawn = world.spawnsT.first ?? SpawnPoint(position: world.center, yaw: 0)
        body = PlayerBody()
        body.position = spawn.position
        previousEye = body.eyePosition
        yaw = spawn.yaw
        pitch = 0
        health = 100
        dead = false
        flashBlind = 0
        damageFlash = 0
        slots = [3: InventoryItem(.knife)]
        if isAimLab {
            slots[1] = InventoryItem(.ak47)
            slots[2] = InventoryItem(.usp)
            armor = 0
            helmet = false
            grenades = [:]
            currentSlot = 1
        } else {
            slots[1] = InventoryItem(.ak47)
            slots[2] = InventoryItem(.glock)
            grenades = [.heGrenade: 1, .flashbang: 2, .smokeGrenade: 1]
            armor = 100
            helmet = true
            currentSlot = 1
        }
        lastSlot = 2
        drawTimer = activeSpec.drawTime
        reloadTimer = 0
        zoomLevel = 0
    }

    func start() {
        input.start()
        audio.stopMusic()
        sessionStart = Date()
    }

    func shutdown() {
        input.stop()
        audio.stopEffects()
        saveTrainingTime()
        stats.save()
    }

    func worldDidLoad() {
        guard !worldReady else { return }
        worldReady = true
        hud.set(\.loading, false)
        audio.play(.draw)
        #if os(macOS)
        capturePointer()
        #else
        hud.set(\.captured, true)
        #endif
    }

    func capturePointer() {
        guard worldReady, !paused, !buyOpen, hud.aimResult == nil else { return }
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
        guard hud.aimResult == nil else { return }
        paused.toggle()
        audio.play(paused ? .uiBack : .uiClick)
        if paused { releasePointer() } else { capturePointer() }
    }

    func toggleBuy() {
        guard !paused, !dead, worldReady, hud.aimResult == nil else { return }
        buyOpen.toggle()
        audio.play(buyOpen ? .uiClick : .uiBack)
        if buyOpen { releasePointer() } else { capturePointer() }
    }

    func restart() {
        paused = false
        buyOpen = false
        pickups.removeAll()
        projectiles.removeAll()
        smokes.removeAll()
        targets.removeAll()
        effects = EffectsSystem()
        effects.quality = settings.particleQuality.multiplier
        killFeed.removeAll()
        aimPhase = .countdown
        aimCountdown = 3.5
        aimTimeLeft = 60
        aimScore = 0
        aimHits = 0
        aimShots = 0
        aimReactionTotal = 0
        finishedSaved = false
        hud.set(\.aimResult, nil)
        for i in dummies.indices { dummies[i].respawn() }
        spawn()
        capturePointer()
    }

    func saveTrainingTime() {
        let elapsed = Date().timeIntervalSince(sessionStart)
        stats.update { $0.trainingSeconds += elapsed }
        sessionStart = Date()
    }

    // MARK: Frame

    func frame(dt: Float, aspect: Float) -> FrameData {
        clock += Double(dt)
        let active = worldReady && !paused && !buyOpen && hud.aimResult == nil
        let sensitivity = Float(settings.mouseSensitivity) * (zoomLevel > 0 ? Float(settings.zoomSensitivity) * zoomFactor : 1)
        var frameInput = input.poll(dt: dt, sensitivity: sensitivity, invertY: settings.invertY)
        if frameInput.wasPressed(.pause) { togglePause() }
        if frameInput.wasPressed(.buy) { toggleBuy() }
        if !active { frameInput = InputFrame() }
        if active && !dead {
            yaw += frameInput.look.x
            pitch = MathX.clamp(pitch + frameInput.look.y, -1.54, 1.54)
            lastLook = frameInput.look
        } else {
            lastLook = .zero
        }
        heldActions = frameInput.held
        pendingPressed.formUnion(frameInput.pressed)
        moveInput = frameInput.move

        if worldReady && !paused {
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
        }
        updateHUD(dt: dt)
        return buildFrame(aspect: aspect)
    }

    var zoomFactor: Float {
        guard zoomLevel > 0, zoomLevel <= activeSpec.zoom.count else { return 1 }
        return activeSpec.zoom[zoomLevel - 1]
    }

    // MARK: Simulation

    func tick(_ dt: Float) {
        time += dt
        updateWorldEntities(dt)
        if isAimLab { updateAimLab(dt) }
        if dead {
            respawnTimer -= dt
            if respawnTimer <= 0 { spawn() }
            return
        }
        let spec = activeSpec
        var maxSpeed = spec.speed
        if zoomLevel > 0 && spec.category == .sniper { maxSpeed *= 0.7 }
        let intent = MoveIntent(forward: moveInput.y, strafe: moveInput.x, jump: heldActions.contains(.jump),
                                crouch: heldActions.contains(.crouch), walk: heldActions.contains(.walk), yaw: yaw)
        let events = body.step(intent: intent, maxSpeed: maxSpeed, dt: dt, world: world)
        if events.landed {
            if events.landingSpeed > 13 {
                damagePlayer((events.landingSpeed - 13) * 9, from: nil)
            }
            if events.landingSpeed > 5 {
                audio.play(.land, volume: min(1, events.landingSpeed / 14))
                viewKick = max(viewKick, min(0.6, events.landingSpeed / 25))
            }
        }
        if events.jumped { audio.play(.jump, volume: 0.5) }
        let speed = body.horizontalSpeed
        if body.onGround && speed > 3.3 && !intent.walk && !body.crouched {
            stepDistance += events.stepDistance
            if stepDistance > 2.2 {
                stepDistance = 0
                playFootstep()
            }
        }
        bobPhase += speed * dt * 1.55

        handleInventoryActions()
        handleWeapon(dt)
        updateTimers(dt)
        collectPickups()
        audio.updateListener(position: body.eyePosition, forward: MathX.forward(yaw: yaw, pitch: pitch))
    }

    private func playFootstep() {
        let below = world.block(Int(floor(body.position.x)), Int(floor(body.position.y - 0.1)), Int(floor(body.position.z)))
        let sound: SoundID
        switch below.info.material {
        case .sand, .foliage, .cloth: sound = .footSand
        case .wood: sound = .footWood
        case .metal: sound = .footMetal
        default: sound = .footStone
        }
        audio.play(sound, volume: 0.7)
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
        updateProjectiles(dt)
        for i in smokes.indices { smokes[i].age += dt }
        smokes.removeAll { !$0.alive }
        for i in pickups.indices { pickups[i].step(dt: dt, world: world) }
        flashBlind = max(0, flashBlind - dt)
        damageFlash = max(0, damageFlash - dt * 1.6)
        shake = max(0, shake - dt * 2.5)
    }

    // MARK: Player damage

    func damagePlayer(_ amount: Float, from source: Vec3?) {
        guard !dead, amount > 0 else { return }
        health -= amount
        damageFlash = min(1, 0.35 + amount / 50)
        shake = max(shake, min(1, amount / 40))
        audio.play(.hurt, volume: min(1, 0.4 + amount / 60))
        if let source {
            let d = source - body.eyePosition
            let angle = atan2(d.x, -d.z) - yaw
            damageAngle = Double(angle)
            damageAngleTimer = 1.2
        }
        #if os(iOS)
        if settings.haptics { UIImpactFeedbackGenerator(style: .heavy).impactOccurred() }
        #endif
        if health <= 0 {
            health = 0
            dead = true
            respawnTimer = 3
            zoomLevel = 0
            pinPulled = false
            addKill(killer: "", victim: L10n.string("hud.you"), weapon: source == nil ? .knife : .heGrenade, headshot: false, wallbang: false, playerKill: false)
        }
    }

    func addKill(killer: String, victim: String, weapon: WeaponID, headshot: Bool, wallbang: Bool, playerKill: Bool) {
        killFeed.append(KillFeedEntry(killer: killer, victim: victim, weapon: weapon, headshot: headshot, wallbang: wallbang, playerKill: playerKill, time: clock))
        if killFeed.count > 5 { killFeed.removeFirst() }
    }

    // MARK: Frame building

    private func updateVisuals(dt: Float) {
        effects.update(dt: dt, world: world)
        muzzleFlash = max(0, muzzleFlash - dt * 22)
        viewKick = MathX.damp(viewKick, 0, rate: 12, dt: dt)
        hitMarkerTimer = max(0, hitMarkerTimer - dt * 3.5)
        let target = activeSpec.recoil(after: recoilShots) * 0.5
        punch = Vec2(MathX.damp(punch.x, target.x, rate: 18, dt: dt), MathX.damp(punch.y, target.y, rate: 18, dt: dt))
        sway = Vec2(MathX.damp(sway.x, -lastLook.x * 1.5, rate: 8, dt: dt), MathX.damp(sway.y, -lastLook.y * 1.5, rate: 8, dt: dt))
    }

    private func buildFrame(aspect: Float) -> FrameData {
        var frame = FrameData()
        frame.world = world
        frame.time = time
        frame.viewDistance = Float(settings.viewDistance)
        frame.aoStrength = settings.shadows ? 1 : 0.35
        frame.directional = settings.shadows ? 1 : 0.5
        frame.nightVision = nightVisionOn ? 1 : 0
        let alpha = MathX.clamp(accumulator / Self.tick, 0, 1)
        let eye = previousEye + (body.eyePosition - previousEye) * alpha
        var camera = CameraState()
        camera.position = eye
        let shakeX = shake > 0 ? sin(time * 53) * shake * 0.012 : 0
        let shakeY = shake > 0 ? cos(time * 47) * shake * 0.012 : 0
        camera.yaw = yaw + punch.x + shakeX
        camera.pitch = MathX.clamp(pitch + punch.y + shakeY, -1.55, 1.55)
        if dead {
            camera.position = eye - Vec3(0, 1.1, 0)
            camera.roll = 0.5
        }
        let horizontal = Float(settings.fieldOfView) * .pi / 180
        camera.fovY = 2 * atan(tan(horizontal / 2) * 0.75) * zoomFactor
        frame.camera = camera
        if !worldReady { return frame }

        let colorblind = settings.colorblindTeams
        for d in dummies {
            frame.opaque.append(contentsOf: d.instances(light: world.brightness(at: d.position + Vec3(0, 1, 0)), colorblind: colorblind))
        }
        for p in projectiles { frame.opaque.append(contentsOf: p.instances(light: world.brightness(at: p.position))) }
        for p in pickups { frame.opaque.append(contentsOf: p.instances(light: world.brightness(at: p.position + Vec3(0, 0.3, 0)), time: time)) }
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
        if pinPulled && settings.grenadeTrajectory && !isAimLab {
            for p in trajectoryPreview() {
                frame.translucent.append(.box(center: p, size: Vec3(repeating: 0.06), color: Vec4(1, 0.8, 0.3, 0.8), emissive: true))
            }
        }
        effects.instances(world: world, time: time, opaque: &frame.opaque, translucent: &frame.translucent)
        if !dead {
            frame.viewModel = viewModelInstances()
        }
        return frame
    }

    // MARK: HUD

    private func updateHUD(dt: Float) {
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
        hud.set(\.spread, (Double(min(1, currentInaccuracy() / 0.11)) * 40).rounded() / 40)
        hud.set(\.hitMarker, (Double(hitMarkerTimer) * 10).rounded() / 10)
        hud.set(\.headshotMarker, headshotMarker)
        hud.set(\.scoped, zoomLevel > 0 && activeSpec.category == .sniper)
        let blind = settings.reduceFlashes ? min(0.7, flashBlind / 2) : min(1, flashBlind / 1.6)
        hud.set(\.flash, (Double(blind) * 30).rounded() / 30)
        hud.set(\.damageFlash, (Double(damageFlash) * 20).rounded() / 20)
        hud.set(\.damageAngle, damageAngle.map { ($0 * 20).rounded() / 20 })
        hud.set(\.nightVision, nightVisionOn)
        hud.set(\.dead, dead)
        hud.set(\.respawnIn, Int(ceil(respawnTimer)))
        hud.set(\.zoneKey, world.zone(at: body.position)?.key ?? "")
        hud.set(\.playerX, (body.position.x * 4).rounded() / 4)
        hud.set(\.playerZ, (body.position.z * 4).rounded() / 4)
        hud.set(\.playerYaw, (yaw * 50).rounded() / 50)
        var slotList: [WeaponSlotInfo] = []
        for s in [1, 2, 3] {
            if let item = slots[s] { slotList.append(WeaponSlotInfo(slot: s, index: 0, weapon: item.weapon, selected: currentSlot == s, count: 0)) }
        }
        for (i, g) in [WeaponID.heGrenade, .flashbang, .smokeGrenade].enumerated() {
            if let c = grenades[g], c > 0 { slotList.append(WeaponSlotInfo(slot: 4, index: i, weapon: g, selected: currentSlot == 4 && currentGrenade == g, count: c)) }
        }
        hud.set(\.slots, slotList)
        hud.set(\.hint, interactionHint())
        let now = clock
        killFeed.removeAll { now - $0.time > 6 }
        damageFeed.removeAll { now - $0.time > 1.4 }
        hud.set(\.killFeed, killFeed)
        hud.set(\.damageFeed, damageFeed)

        hudTimer += dt
        guard hudTimer > 0.1 else { return }
        hudTimer = 0
        if isAimLab {
            hud.set(\.aimScore, aimScore)
            hud.set(\.aimTimeLeft, Int(ceil(aimTimeLeft)))
            hud.set(\.aimHits, aimHits)
            hud.set(\.aimShots, aimShots)
            hud.set(\.aimCountdown, aimPhase == .countdown ? Int(ceil(aimCountdown)) : 0)
            hud.set(\.timerText, Self.format(seconds: Int(ceil(aimTimeLeft))))
        } else {
            hud.set(\.timerText, Self.format(seconds: Int(time)))
        }
        hud.set(\.radarBlips, dummies.filter(\.alive).map { RadarBlip(x: $0.position.x, z: $0.position.z, terrorist: $0.isTerrorist) })
    }

    static func format(seconds: Int) -> String {
        String(format: "%d:%02d", seconds / 60, seconds % 60)
    }

    private func interactionHint() -> String? {
        if let p = nearestPickup(), slots[p.weapon.spec.category.slot] != nil {
            return L10n.format("hud.swap", p.weapon.spec.displayName)
        }
        if dead { return nil }
        return nil
    }
}
