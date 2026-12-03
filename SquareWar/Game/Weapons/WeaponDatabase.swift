//
//  WeaponDatabase.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import simd

nonisolated enum WeaponCategory: String, CaseIterable, Sendable {
    case knife, pistol, shotgun, smg, rifle, sniper, machineGun, grenade, objective

    var titleKey: String { "category.\(rawValue)" }

    /// Inventory slot: 1 primary, 2 pistol, 3 knife, 4 grenades, 5 the bomb.
    var slot: Int {
        switch self {
        case .knife: 3
        case .pistol: 2
        case .grenade: 4
        case .objective: 5
        default: 1
        }
    }
}

nonisolated enum TeamRestriction: Sendable { case both, terrorist, counterTerrorist }

nonisolated enum WeaponID: String, CaseIterable, Sendable {
    case knife, usp, glock, deagle, elites, fiveseven
    case m3, xm1014, mp5, p90, mac10, tmp
    case galil, famas, ak47, m4a1, sg552, aug, scout, awp, m249
    case heGrenade, flashbang, smokeGrenade, incendiary, decoy
    case c4

    var spec: WeaponSpec { WeaponDatabase.spec(self) }
    var isGrenade: Bool { spec.category == .grenade }

    /// Grenades in the order of the inventory, the buy menu and slot 4.
    static let grenadeOrder: [WeaponID] = [.heGrenade, .flashbang, .smokeGrenade, .incendiary, .decoy]

    /// How many of this grenade a soldier can carry.
    var grenadeCap: Int { self == .flashbang ? 2 : 1 }
}

/// How a weapon looks in the hand, assembled from boxes by `WeaponModel`.
nonisolated struct ModelStyle: Sendable {
    var length: Float = 0.5
    var height: Float = 0.08
    var barrel: Float = 0.2
    var stock: Float = 0.16
    var magazine: Float = 0.12
    var curvedMag = false
    var scope = false
    var bullpup = false
    var box = false
    var pump = false
    var dual = false
    var silencerLength: Float = 0
    var body = Vec3(0.18, 0.18, 0.2)
    var accent = Vec3(0.35, 0.25, 0.15)
    var metal = Vec3(0.28, 0.29, 0.31)
}

/// Every number that defines how a weapon behaves.
nonisolated struct WeaponSpec: Sendable {
    var id: WeaponID
    var category: WeaponCategory
    var name: String
    var fictionalName: String
    var price: Int
    var team: TeamRestriction = .both
    var damage: Float = 30
    var armorPenetration: Float = 0.7
    var rangeModifier: Float = 0.9
    var penetration: Int = 1
    var fireInterval: Float = 0.1
    var automatic = false
    var magazine = 30
    var reserve = 90
    var reloadTime: Float = 2.5
    var drawTime: Float = 0.6
    var speed: Float = 5.6
    var pellets = 1
    var spreadBase: Float = 0.004
    var spreadMove: Float = 0.06
    var spreadAir: Float = 0.25
    var spreadFire: Float = 0.006
    var crouchFactor: Float = 0.75
    var recoilVertical: Float = 0.008
    var recoilHorizontal: Float = 0.004
    var recoilMax: Float = 0.12
    var recoilRecovery: Float = 9
    var zoom: [Float] = []
    var sound: SoundID = .rifle
    var killReward = 300
    var silencerToggle = false
    var model = ModelStyle()

    var displayName: String { GameConstants.useFictionalWeaponNames ? fictionalName : name }

    /// Accumulated view kick after `shots` bullets of a spray, in radians (yaw, pitch).
    func recoil(after shots: Float) -> Vec2 {
        let n = max(0, shots)
        let vertical = min(recoilMax, recoilVertical * n * (1 - min(n, 12) * 0.025))
        let seed = Float(id.rawValue.count)
        let sway = n > 4 ? sin((n - 4) * 0.55 + seed) * recoilHorizontal * min(n - 4, 8) : sin(n * 1.7 + seed) * recoilHorizontal * 0.3
        return Vec2(sway, vertical)
    }
}

nonisolated enum GameConstants {
    /// Swaps every weapon name for an original fictional name at once.
    static let useFictionalWeaponNames = false
    /// Fixed simulation rate of the game logic.
    static let tickRate: Float = 64
}

enum WeaponDatabase {
    static let buyCategories: [WeaponCategory] = [.pistol, .shotgun, .smg, .rifle, .sniper, .machineGun, .grenade]

    static func weapons(in category: WeaponCategory) -> [WeaponID] {
        WeaponID.allCases.filter { $0.spec.category == category }
    }

    static func displayName(forKey key: String) -> String {
        WeaponID(rawValue: key)?.spec.displayName ?? key
    }

    nonisolated private static let table: [WeaponID: WeaponSpec] = Dictionary(uniqueKeysWithValues: WeaponID.allCases.map { ($0, make($0)) })

    nonisolated static func spec(_ id: WeaponID) -> WeaponSpec {
        table[id] ?? make(id)
    }

    // swiftlint:disable:next function_body_length cyclomatic_complexity
    nonisolated private static func make(_ id: WeaponID) -> WeaponSpec {
        var s = WeaponSpec(id: id, category: .rifle, name: "", fictionalName: "", price: 0)
        let black = Vec3(0.13, 0.13, 0.14), dark = Vec3(0.2, 0.2, 0.22), wood = Vec3(0.5, 0.3, 0.15)
        let tan = Vec3(0.62, 0.52, 0.36), olive = Vec3(0.3, 0.34, 0.24), steel = Vec3(0.55, 0.57, 0.6)
        switch id {
        case .knife:
            s.category = .knife; s.name = "Knife"; s.fictionalName = "Blade"; s.damage = 40; s.fireInterval = 0.42
            s.automatic = true; s.magazine = 0; s.reserve = 0; s.speed = 6.3; s.drawTime = 0.4; s.sound = .knifeSwing
            s.killReward = 1500; s.armorPenetration = 0.85
            s.model = ModelStyle(length: 0.26, height: 0.035, body: steel, accent: black, metal: steel)
        case .usp:
            s.category = .pistol; s.name = "USP .45"; s.fictionalName = "Guardian 45"; s.team = .counterTerrorist
            s.damage = 34; s.armorPenetration = 0.5; s.rangeModifier = 0.79; s.fireInterval = 0.16; s.magazine = 12; s.reserve = 100
            s.reloadTime = 2.7; s.speed = 6.1; s.spreadBase = 0.004; s.spreadMove = 0.035; s.spreadAir = 0.12; s.spreadFire = 0.012
            s.recoilVertical = 0.026; s.recoilHorizontal = 0.006; s.recoilMax = 0.08; s.sound = .pistol; s.silencerToggle = true
            s.model = ModelStyle(length: 0.2, height: 0.06, barrel: 0.02, stock: 0, magazine: 0.08, body: black, accent: dark, metal: dark)
        case .glock:
            s.category = .pistol; s.name = "Glock 18"; s.fictionalName = "Viper 18"; s.team = .terrorist
            s.damage = 25; s.armorPenetration = 0.47; s.rangeModifier = 0.75; s.fireInterval = 0.14; s.magazine = 20; s.reserve = 120
            s.reloadTime = 2.3; s.speed = 6.1; s.spreadBase = 0.005; s.spreadMove = 0.035; s.spreadAir = 0.12; s.spreadFire = 0.012
            s.recoilVertical = 0.02; s.recoilHorizontal = 0.006; s.recoilMax = 0.07; s.sound = .pistol
            s.model = ModelStyle(length: 0.19, height: 0.06, barrel: 0.01, stock: 0, magazine: 0.08, body: dark, accent: black, metal: black)
        case .deagle:
            s.category = .pistol; s.name = "Desert Eagle"; s.fictionalName = "Hammer 50"; s.price = 650
            s.damage = 54; s.armorPenetration = 0.93; s.rangeModifier = 0.81; s.penetration = 2; s.fireInterval = 0.24; s.magazine = 7; s.reserve = 35
            s.reloadTime = 2.2; s.speed = 6.0; s.spreadBase = 0.005; s.spreadMove = 0.06; s.spreadAir = 0.2; s.spreadFire = 0.03
            s.recoilVertical = 0.055; s.recoilHorizontal = 0.012; s.recoilMax = 0.14; s.recoilRecovery = 5; s.sound = .pistolHeavy
            s.model = ModelStyle(length: 0.26, height: 0.075, barrel: 0.03, stock: 0, magazine: 0.08, body: steel, accent: black, metal: steel)
        case .elites:
            s.category = .pistol; s.name = "Dual Berettas"; s.fictionalName = "Twin Fangs"; s.price = 800; s.team = .terrorist
            s.damage = 36; s.armorPenetration = 0.57; s.rangeModifier = 0.75; s.fireInterval = 0.12; s.magazine = 30; s.reserve = 120
            s.reloadTime = 4.4; s.speed = 6.0; s.spreadBase = 0.006; s.spreadMove = 0.04; s.spreadAir = 0.15; s.spreadFire = 0.014
            s.recoilVertical = 0.022; s.recoilHorizontal = 0.008; s.recoilMax = 0.08; s.sound = .pistol
            s.model = ModelStyle(length: 0.2, height: 0.055, barrel: 0.02, stock: 0, magazine: 0.08, dual: true, body: steel, accent: black, metal: steel)
        case .fiveseven:
            s.category = .pistol; s.name = "Five-SeveN"; s.fictionalName = "Needle 57"; s.price = 750; s.team = .counterTerrorist
            s.damage = 25; s.armorPenetration = 0.9; s.rangeModifier = 0.79; s.fireInterval = 0.14; s.magazine = 20; s.reserve = 100
            s.reloadTime = 3.2; s.speed = 6.1; s.spreadBase = 0.004; s.spreadMove = 0.035; s.spreadAir = 0.12; s.spreadFire = 0.012
            s.recoilVertical = 0.02; s.recoilHorizontal = 0.005; s.recoilMax = 0.07; s.sound = .pistol
            s.model = ModelStyle(length: 0.2, height: 0.058, barrel: 0.01, stock: 0, magazine: 0.08, body: Vec3(0.28, 0.27, 0.22), accent: black, metal: dark)
        case .m3:
            s.category = .shotgun; s.name = "M3"; s.fictionalName = "Breacher"; s.price = 1700
            s.damage = 20; s.pellets = 9; s.armorPenetration = 0.5; s.rangeModifier = 0.7; s.fireInterval = 0.88; s.magazine = 8; s.reserve = 32
            s.reloadTime = 3.6; s.speed = 5.5; s.spreadBase = 0.055; s.spreadMove = 0.02; s.spreadAir = 0.1; s.spreadFire = 0
            s.recoilVertical = 0.07; s.recoilHorizontal = 0.01; s.recoilMax = 0.1; s.recoilRecovery = 3; s.sound = .shotgun; s.killReward = 900
            s.model = ModelStyle(length: 0.62, height: 0.08, barrel: 0.25, stock: 0.2, magazine: 0, pump: true, body: black, accent: black, metal: dark)
        case .xm1014:
            s.category = .shotgun; s.name = "XM1014"; s.fictionalName = "Auto-Breacher"; s.price = 3000
            s.damage = 20; s.pellets = 6; s.armorPenetration = 0.6; s.rangeModifier = 0.7; s.fireInterval = 0.25; s.automatic = true; s.magazine = 7; s.reserve = 32
            s.reloadTime = 3.2; s.speed = 5.4; s.spreadBase = 0.05; s.spreadMove = 0.02; s.spreadAir = 0.1; s.spreadFire = 0.005
            s.recoilVertical = 0.04; s.recoilHorizontal = 0.012; s.recoilMax = 0.12; s.recoilRecovery = 4; s.sound = .shotgun; s.killReward = 900
            s.model = ModelStyle(length: 0.62, height: 0.085, barrel: 0.24, stock: 0.2, magazine: 0, pump: true, body: dark, accent: black, metal: dark)
        case .mp5:
            s.category = .smg; s.name = "MP5"; s.fictionalName = "Hornet"; s.price = 1500
            s.damage = 26; s.armorPenetration = 0.5; s.rangeModifier = 0.84; s.fireInterval = 0.08; s.automatic = true; s.magazine = 30; s.reserve = 120
            s.reloadTime = 2.6; s.speed = 6.0; s.spreadBase = 0.005; s.spreadMove = 0.03; s.spreadAir = 0.15; s.spreadFire = 0.0035
            s.recoilVertical = 0.0065; s.recoilHorizontal = 0.004; s.recoilMax = 0.07; s.sound = .smg; s.killReward = 600
            s.model = ModelStyle(length: 0.42, height: 0.08, barrel: 0.06, stock: 0.14, magazine: 0.12, curvedMag: true, body: black, accent: black, metal: dark)
        case .p90:
            s.category = .smg; s.name = "P90"; s.fictionalName = "Swarm"; s.price = 2350
            s.damage = 26; s.armorPenetration = 0.65; s.rangeModifier = 0.84; s.fireInterval = 0.07; s.automatic = true; s.magazine = 50; s.reserve = 100
            s.reloadTime = 3.3; s.speed = 5.9; s.spreadBase = 0.006; s.spreadMove = 0.03; s.spreadAir = 0.15; s.spreadFire = 0.003
            s.recoilVertical = 0.005; s.recoilHorizontal = 0.004; s.recoilMax = 0.06; s.sound = .smg; s.killReward = 300
            s.model = ModelStyle(length: 0.44, height: 0.11, barrel: 0.04, stock: 0, magazine: 0, bullpup: true, body: dark, accent: black, metal: black)
        case .mac10:
            s.category = .smg; s.name = "MAC-10"; s.fictionalName = "Rattler"; s.price = 1400; s.team = .terrorist
            s.damage = 29; s.armorPenetration = 0.55; s.rangeModifier = 0.82; s.fireInterval = 0.075; s.automatic = true; s.magazine = 30; s.reserve = 100
            s.reloadTime = 3.1; s.speed = 6.0; s.spreadBase = 0.008; s.spreadMove = 0.035; s.spreadAir = 0.15; s.spreadFire = 0.0045
            s.recoilVertical = 0.008; s.recoilHorizontal = 0.006; s.recoilMax = 0.08; s.sound = .smg; s.killReward = 600
            s.model = ModelStyle(length: 0.28, height: 0.1, barrel: 0.04, stock: 0, magazine: 0.14, body: dark, accent: black, metal: black)
        case .tmp:
            s.category = .smg; s.name = "TMP"; s.fictionalName = "Whisper"; s.price = 1250; s.team = .counterTerrorist
            s.damage = 26; s.armorPenetration = 0.55; s.rangeModifier = 0.84; s.fireInterval = 0.07; s.automatic = true; s.magazine = 30; s.reserve = 120
            s.reloadTime = 2.1; s.speed = 6.0; s.spreadBase = 0.007; s.spreadMove = 0.03; s.spreadAir = 0.15; s.spreadFire = 0.004
            s.recoilVertical = 0.006; s.recoilHorizontal = 0.005; s.recoilMax = 0.07; s.sound = .silenced; s.killReward = 600
            s.model = ModelStyle(length: 0.3, height: 0.09, barrel: 0.04, stock: 0, magazine: 0.12, silencerLength: 0.14, body: black, accent: dark, metal: black)
        case .galil:
            s.category = .rifle; s.name = "Galil"; s.fictionalName = "Desert Fox"; s.price = 2000; s.team = .terrorist
            s.damage = 30; s.armorPenetration = 0.77; s.rangeModifier = 0.98; s.penetration = 2; s.fireInterval = 0.09; s.automatic = true
            s.magazine = 35; s.reserve = 90; s.reloadTime = 2.9; s.speed = 5.6; s.spreadBase = 0.005; s.spreadFire = 0.006
            s.recoilVertical = 0.0085; s.recoilHorizontal = 0.005; s.sound = .rifle
            s.model = ModelStyle(length: 0.66, height: 0.085, barrel: 0.16, stock: 0.2, magazine: 0.15, curvedMag: true, body: olive, accent: tan, metal: dark)
        case .famas:
            s.category = .rifle; s.name = "FAMAS"; s.fictionalName = "Bullpup F1"; s.price = 2250; s.team = .counterTerrorist
            s.damage = 30; s.armorPenetration = 0.7; s.rangeModifier = 0.96; s.penetration = 2; s.fireInterval = 0.09; s.automatic = true
            s.magazine = 25; s.reserve = 90; s.reloadTime = 3.3; s.speed = 5.6; s.spreadBase = 0.005; s.spreadFire = 0.006
            s.recoilVertical = 0.008; s.recoilHorizontal = 0.004; s.sound = .rifle
            s.model = ModelStyle(length: 0.6, height: 0.1, barrel: 0.14, stock: 0, magazine: 0.1, bullpup: true, body: dark, accent: black, metal: black)
        case .ak47:
            s.category = .rifle; s.name = "AK-47"; s.fictionalName = "Kalash"; s.price = 2500; s.team = .terrorist
            s.damage = 36; s.armorPenetration = 0.77; s.rangeModifier = 0.98; s.penetration = 2; s.fireInterval = 0.1; s.automatic = true
            s.magazine = 30; s.reserve = 90; s.reloadTime = 2.5; s.speed = 5.5; s.spreadBase = 0.005; s.spreadMove = 0.07; s.spreadFire = 0.008
            s.recoilVertical = 0.011; s.recoilHorizontal = 0.007; s.recoilMax = 0.15; s.recoilRecovery = 8; s.sound = .rifleHeavy
            s.model = ModelStyle(length: 0.7, height: 0.085, barrel: 0.18, stock: 0.22, magazine: 0.17, curvedMag: true, body: wood, accent: wood, metal: dark)
        case .m4a1:
            s.category = .rifle; s.name = "M4A1"; s.fictionalName = "Sentinel"; s.price = 3100; s.team = .counterTerrorist
            s.damage = 33; s.armorPenetration = 0.7; s.rangeModifier = 0.97; s.penetration = 2; s.fireInterval = 0.09; s.automatic = true
            s.magazine = 30; s.reserve = 90; s.reloadTime = 3.1; s.speed = 5.7; s.spreadBase = 0.004; s.spreadFire = 0.0065
            s.recoilVertical = 0.009; s.recoilHorizontal = 0.005; s.sound = .rifle; s.silencerToggle = true
            s.model = ModelStyle(length: 0.66, height: 0.085, barrel: 0.16, stock: 0.18, magazine: 0.13, body: black, accent: dark, metal: black)
        case .sg552:
            s.category = .rifle; s.name = "SG 552"; s.fictionalName = "Scope Rifle T"; s.price = 3500; s.team = .terrorist
            s.damage = 33; s.armorPenetration = 0.7; s.rangeModifier = 0.955; s.penetration = 2; s.fireInterval = 0.09; s.automatic = true
            s.magazine = 30; s.reserve = 90; s.reloadTime = 3.0; s.speed = 5.4; s.spreadBase = 0.004; s.spreadFire = 0.0065
            s.recoilVertical = 0.0095; s.recoilHorizontal = 0.005; s.zoom = [0.55]; s.sound = .rifle
            s.model = ModelStyle(length: 0.64, height: 0.09, barrel: 0.14, stock: 0.18, magazine: 0.14, curvedMag: true, scope: true, body: olive, accent: black, metal: dark)
        case .aug:
            s.category = .rifle; s.name = "AUG"; s.fictionalName = "Scope Rifle CT"; s.price = 3500; s.team = .counterTerrorist
            s.damage = 32; s.armorPenetration = 0.7; s.rangeModifier = 0.96; s.penetration = 2; s.fireInterval = 0.09; s.automatic = true
            s.magazine = 30; s.reserve = 90; s.reloadTime = 3.3; s.speed = 5.5; s.spreadBase = 0.004; s.spreadFire = 0.006
            s.recoilVertical = 0.009; s.recoilHorizontal = 0.004; s.zoom = [0.55]; s.sound = .rifle
            s.model = ModelStyle(length: 0.6, height: 0.1, barrel: 0.14, stock: 0, magazine: 0.1, scope: true, bullpup: true, body: Vec3(0.32, 0.38, 0.3), accent: black, metal: black)
        case .scout:
            s.category = .sniper; s.name = "Scout"; s.fictionalName = "Sparrow"; s.price = 2750
            s.damage = 75; s.armorPenetration = 0.85; s.rangeModifier = 0.98; s.penetration = 3; s.fireInterval = 1.2
            s.magazine = 10; s.reserve = 90; s.reloadTime = 2.0; s.speed = 6.0; s.spreadBase = 0.002; s.spreadMove = 0.1; s.spreadAir = 0.05; s.spreadFire = 0
            s.recoilVertical = 0.04; s.recoilHorizontal = 0.005; s.recoilMax = 0.05; s.recoilRecovery = 4; s.zoom = [0.4, 0.15]; s.sound = .sniper
            s.model = ModelStyle(length: 0.74, height: 0.07, barrel: 0.28, stock: 0.22, magazine: 0.06, scope: true, body: dark, accent: black, metal: dark)
        case .awp:
            s.category = .sniper; s.name = "AWP"; s.fictionalName = "Thunder"; s.price = 4750
            s.damage = 115; s.armorPenetration = 0.97; s.rangeModifier = 0.99; s.penetration = 3; s.fireInterval = 1.45
            s.magazine = 10; s.reserve = 30; s.reloadTime = 3.6; s.speed = 5.2; s.spreadBase = 0.001; s.spreadMove = 0.15; s.spreadAir = 0.3; s.spreadFire = 0
            s.recoilVertical = 0.06; s.recoilHorizontal = 0.006; s.recoilMax = 0.07; s.recoilRecovery = 3; s.zoom = [0.4, 0.1]; s.sound = .sniperHeavy
            s.killReward = 100
            s.model = ModelStyle(length: 0.84, height: 0.1, barrel: 0.3, stock: 0.26, magazine: 0.07, scope: true, body: Vec3(0.3, 0.38, 0.26), accent: black, metal: dark)
        case .m249:
            s.category = .machineGun; s.name = "M249"; s.fictionalName = "Brick Saw"; s.price = 5750
            s.damage = 32; s.armorPenetration = 0.8; s.rangeModifier = 0.97; s.penetration = 2; s.fireInterval = 0.08; s.automatic = true
            s.magazine = 100; s.reserve = 200; s.reloadTime = 4.7; s.speed = 5.2; s.spreadBase = 0.01; s.spreadMove = 0.08; s.spreadFire = 0.005
            s.recoilVertical = 0.008; s.recoilHorizontal = 0.008; s.recoilMax = 0.11; s.sound = .lmg
            s.model = ModelStyle(length: 0.76, height: 0.1, barrel: 0.24, stock: 0.2, magazine: 0.1, box: true, body: black, accent: olive, metal: dark)
        case .heGrenade:
            s.category = .grenade; s.name = "HE Grenade"; s.fictionalName = "Boom Cube"; s.price = 300; s.damage = 98; s.magazine = 0; s.reserve = 0
            s.speed = 6.1; s.drawTime = 0.5; s.model = ModelStyle(body: Vec3(0.3, 0.38, 0.22), accent: dark, metal: steel)
        case .flashbang:
            s.category = .grenade; s.name = "Flashbang"; s.fictionalName = "Sun Cube"; s.price = 200; s.damage = 0; s.magazine = 0; s.reserve = 0
            s.speed = 6.1; s.drawTime = 0.5; s.model = ModelStyle(body: Vec3(0.75, 0.76, 0.78), accent: Vec3(0.2, 0.3, 0.7), metal: steel)
        case .c4:
            s.category = .objective; s.name = "Bomb"; s.fictionalName = "Bomb"; s.price = 0; s.damage = 500; s.magazine = 0; s.reserve = 0
            s.speed = 6.0; s.drawTime = 0.6; s.team = .terrorist; s.sound = .bombBeep
            s.model = ModelStyle(body: Vec3(0.3, 0.32, 0.26), accent: Vec3(0.75, 0.15, 0.1), metal: dark)
        case .smokeGrenade:
            s.category = .grenade; s.name = "Smoke Grenade"; s.fictionalName = "Fog Cube"; s.price = 300; s.damage = 0; s.magazine = 0; s.reserve = 0
            s.speed = 6.1; s.drawTime = 0.5; s.model = ModelStyle(body: Vec3(0.45, 0.47, 0.5), accent: Vec3(0.85, 0.85, 0.3), metal: steel)
        case .incendiary:
            s.category = .grenade; s.name = "Incendiary"; s.fictionalName = "Ember Cube"; s.price = 500; s.damage = 40
            s.magazine = 0; s.reserve = 0; s.speed = 6.1; s.drawTime = 0.5; s.killReward = 300
            s.model = ModelStyle(body: Vec3(0.62, 0.2, 0.08), accent: Vec3(0.95, 0.55, 0.1), metal: steel)
        case .decoy:
            s.category = .grenade; s.name = "Decoy"; s.fictionalName = "Echo Cube"; s.price = 50; s.damage = 0; s.magazine = 0; s.reserve = 0
            s.speed = 6.1; s.drawTime = 0.5; s.model = ModelStyle(body: Vec3(0.3, 0.42, 0.3), accent: Vec3(0.9, 0.9, 0.85), metal: steel)
        }
        return s
    }
}

/// Equipment that is bought rather than held.
nonisolated enum Equipment: String, CaseIterable, Sendable {
    case kevlar, kevlarHelmet, defuseKit, nightVision

    var price: Int {
        switch self {
        case .kevlar: 650
        case .kevlarHelmet: 1000
        case .defuseKit: 200
        case .nightVision: 1250
        }
    }

    var titleKey: String { "equipment.\(rawValue)" }

    var symbol: String {
        switch self {
        case .kevlar: "shield.fill"
        case .kevlarHelmet: "shield.lefthalf.filled"
        case .defuseKit: "scissors"
        case .nightVision: "eye.fill"
        }
    }
}
