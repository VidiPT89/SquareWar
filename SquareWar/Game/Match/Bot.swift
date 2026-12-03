//
//  Bot.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import simd

/// What a bot is doing right now.
enum BotState: Equatable {
    case buying
    case moving
    case holding
    case combat
    case planting
    case defusing
    case seekingBomb
    case escorting
    case following
    case dead
}

/// How a difficulty level plays.
struct BotSkill {
    var reaction: Float
    var aimError: Float
    var turnSpeed: Float
    var recoilControl: Float
    var fieldOfView: Float
    var grenadeChance: Float
    var headshotBias: Float
    var talks: Bool

    static func of(_ d: BotDifficulty) -> BotSkill {
        switch d {
        case .beginner: BotSkill(reaction: 1.05, aimError: 0.16, turnSpeed: 2.4, recoilControl: 0.1, fieldOfView: 1.4, grenadeChance: 0, headshotBias: 0.02, talks: false)
        case .easy: BotSkill(reaction: 0.75, aimError: 0.11, turnSpeed: 3.2, recoilControl: 0.2, fieldOfView: 1.6, grenadeChance: 0.1, headshotBias: 0.05, talks: false)
        case .normal: BotSkill(reaction: 0.45, aimError: 0.065, turnSpeed: 5, recoilControl: 0.5, fieldOfView: 1.9, grenadeChance: 0.35, headshotBias: 0.2, talks: true)
        case .hard: BotSkill(reaction: 0.28, aimError: 0.035, turnSpeed: 7.5, recoilControl: 0.75, fieldOfView: 2.1, grenadeChance: 0.6, headshotBias: 0.4, talks: true)
        case .expert: BotSkill(reaction: 0.17, aimError: 0.018, turnSpeed: 11, recoilControl: 0.92, fieldOfView: 2.3, grenadeChance: 0.85, headshotBias: 0.6, talks: true)
        }
    }
}

/// A soldier controlled by the game (or, on a network host, by another player's input).
struct Bot {
    let id: Int
    var name: String
    var team: Team
    var difficulty: BotDifficulty
    var skill: BotSkill
    /// 0 careful, 1 reckless.
    var aggression: Float
    var prefersSniper: Bool
    var skinTone: Float
    /// Index of the remote player driving this soldier on a network host, nil for a bot.
    var remotePeer: String?

    // Body and health
    var body = PlayerBody()
    var yaw: Float = 0
    var pitch: Float = 0
    var health: Float = 100
    var armor: Float = 0
    var helmet = false
    var defuseKit = false
    var alive = true
    var deathTimer: Float = 0
    var hitFlash: Float = 0
    var walkPhase: Float = 0
    var stepDistance: Float = 0
    var spawnProtection: Float = 0
    var flashBlind: Float = 0

    // Inventory
    var money = MatchRules.startMoney
    var primary: InventoryItem?
    var pistol: InventoryItem?
    var grenades: [WeaponID: Int] = [:]
    var slot = 2
    var hasBomb = false
    /// The round is lost: hide and keep the weapons for the next one.
    var saving = false
    var armsRaceLevel = 0

    // Weapon state
    var fireCooldown: Float = 0
    var reloadTimer: Float = 0
    var drawTimer: Float = 0
    var recoilShots: Float = 0
    var timeSinceShot: Float = 10
    var muzzleFlash: Float = 0
    var burstLeft = 0

    // Score
    var line = Scoreline()
    var damageTakenFrom: [Combatant: Float] = [:]

    // Mind
    var state: BotState = .buying
    var path: [Vec3] = []
    var pathIndex = 0
    var goal: Vec3?
    var repathTimer: Float = 0
    var enemy: Combatant?
    var enemyVisible = false
    var reactionTimer: Float = 0
    var lastSeenPosition: Vec3?
    var lastSeenTime: Double = -100
    var heardPosition: Vec3?
    var heardTime: Double = -100
    var aimOffset = Vec2.zero
    var thinkTimer: Float = 0
    var holdPoint: Vec3?
    var holdYaw: Float = 0
    var holdTimer: Float = 0
    var stuckTimer: Float = 0
    var lastProgress = Vec3.zero
    var strafeDirection: Float = 1
    var strafeTimer: Float = 0
    var crouching = false
    var jumpRequest = false
    var walkQuietly = false
    var targetSite = 0
    var followTarget: Combatant?
    var actionProgress: Float = 0
    var grenadeCooldown: Float = 0
    var radioCooldown: Float = 0
    var lookAround: Float = 0
    var escortHostage: Int?

    init(id: Int, name: String, team: Team, difficulty: BotDifficulty, rng: inout SeededRandom) {
        self.id = id
        self.name = name
        self.team = team
        self.difficulty = difficulty
        skill = BotSkill.of(difficulty)
        aggression = rng.unit()
        prefersSniper = rng.unit() < 0.22
        skinTone = rng.unit()
        pistol = InventoryItem(team.startPistol)
        thinkTimer = rng.range(0, 0.2)
        strafeDirection = rng.unit() < 0.5 ? -1 : 1
    }

    var weapon: WeaponID {
        switch slot {
        case 1: primary?.weapon ?? .knife
        case 2: pistol?.weapon ?? .knife
        case 4: [WeaponID.heGrenade, .flashbang, .smokeGrenade].first { (grenades[$0] ?? 0) > 0 } ?? .knife
        default: .knife
        }
    }

    var item: InventoryItem? {
        get { slot == 1 ? primary : (slot == 2 ? pistol : nil) }
        set {
            if slot == 1 { primary = newValue } else if slot == 2 { pistol = newValue }
        }
    }

    var eye: Vec3 { body.eyePosition }

    var forward: Vec3 { MathX.forward(yaw: yaw, pitch: pitch) }

    func look(colorblindOverride: Bool = false) -> SoldierLook {
        SoldierLook(position: body.position, yaw: yaw, pitch: pitch, crouch: body.crouchBlend, walkPhase: walkPhase,
                    walkAmount: min(1, body.horizontalSpeed / 4), fall: alive ? 0 : min(1, deathTimer * 3.2), hitFlash: hitFlash,
                    team: team, helmet: helmet, armor: armor > 0, weapon: alive ? weapon : nil, skinTone: skinTone,
                    muzzleFlash: muzzleFlash, climbing: body.climbing)
    }

    /// Prepares the bot for a new life at a spawn point.
    mutating func respawn(at spawn: SpawnPoint, keepGear: Bool) {
        body = PlayerBody()
        body.position = spawn.position
        yaw = spawn.yaw
        pitch = 0
        health = 100
        alive = true
        deathTimer = 0
        saving = false
        flashBlind = 0
        hitFlash = 0
        if !keepGear {
            primary = nil
            pistol = InventoryItem(team.startPistol)
            grenades = [:]
            armor = 0
            helmet = false
            defuseKit = false
        } else {
            if var p = primary { p.reserve = p.weapon.spec.reserve; p.clip = p.weapon.spec.magazine; primary = p }
            if var p = pistol { p.reserve = p.weapon.spec.reserve; p.clip = p.weapon.spec.magazine; pistol = p }
        }
        slot = primary != nil ? 1 : 2
        fireCooldown = 0
        reloadTimer = 0
        drawTimer = 0.5
        recoilShots = 0
        state = .buying
        path = []
        pathIndex = 0
        goal = nil
        enemy = nil
        enemyVisible = false
        lastSeenPosition = nil
        heardPosition = nil
        holdPoint = nil
        followTarget = nil
        actionProgress = 0
        damageTakenFrom = [:]
        escortHostage = nil
        line.roundKills = 0
    }
}

/// A civilian waiting to be led to the rescue zone.
struct Hostage {
    var body = PlayerBody()
    var yaw: Float
    var spawn: Vec3
    var health: Float = 100
    var alive = true
    var rescued = false
    var leader: Combatant?
    var path: [Vec3] = []
    var pathIndex = 0
    var repathTimer: Float = 0
    var walkPhase: Float = 0
    var deathTimer: Float = 0
    var hitFlash: Float = 0
    var skinTone: Float

    init(at position: Vec3, yaw: Float, skinTone: Float) {
        body.position = position
        spawn = position
        self.yaw = yaw
        self.skinTone = skinTone
    }

    var look: SoldierLook {
        SoldierLook(position: body.position, yaw: yaw, crouch: leader == nil && alive ? 1 : 0, walkPhase: walkPhase,
                    walkAmount: min(1, body.horizontalSpeed / 4), fall: alive ? 0 : min(1, deathTimer * 3.2), hitFlash: hitFlash,
                    team: nil, skinTone: skinTone, civilian: true)
    }
}

/// Neutral, original names for the bots.
enum BotNames {
    static let all = [
        "Ash", "Birch", "Cobalt", "Dune", "Ember", "Flint", "Granite", "Harbor", "Indigo", "Juniper",
        "Kestrel", "Lumen", "Mortar", "Nimbus", "Onyx", "Pike", "Quartz", "Rook", "Slate", "Tundra",
        "Umber", "Vale", "Wren", "Xeno", "Yarrow", "Zinc", "Basalt", "Cinder", "Drift", "Fable"
    ]
}
