//
//  HUDModel.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI
import Observation

struct KillFeedEntry: Identifiable, Equatable {
    let id = UUID()
    var killer: String
    var victim: String
    var weapon: WeaponID
    var headshot: Bool
    var wallbang: Bool
    var playerKill: Bool
    var time: Double
}

struct DamageEntry: Identifiable, Equatable {
    let id = UUID()
    var amount: Int
    var zoneKey: String
    var headshot: Bool
    var time: Double
}

struct RadarBlip: Equatable {
    var x: Float
    var z: Float
    var terrorist: Bool
}

struct WeaponSlotInfo: Identifiable, Equatable {
    var id: Int { slot * 100 + index }
    var slot: Int
    var index: Int
    var weapon: WeaponID
    var selected: Bool
    var count: Int
}

struct AimLabResult: Equatable {
    var score: Int
    var hits: Int
    var shots: Int
    var reaction: Double
    var best: Bool

    var accuracy: Double { shots > 0 ? Double(hits) / Double(shots) : 0 }
}

/// What the HUD shows. Values are only written when they change, so SwiftUI redraws as little as possible.
@Observable
final class HUDModel {
    var health = 100
    var armor = 0
    var helmet = false
    var money = 0
    var infiniteMoney = true
    var weapon: WeaponID = .knife
    var clip = 0
    var reserve = 0
    var reloading = false
    var reloadProgress: Double = 0
    var slots: [WeaponSlotInfo] = []
    var spread: Double = 0
    var hitMarker: Double = 0
    var headshotMarker = false
    var scoped = false
    var flash: Double = 0
    var damageFlash: Double = 0
    var damageAngle: Double?
    var killFeed: [KillFeedEntry] = []
    var damageFeed: [DamageEntry] = []
    var zoneKey = ""
    var fps = 0
    var timerText = "0:00"
    var hint: String?
    var nightVision = false
    var dead = false
    var respawnIn = 0
    var radarBlips: [RadarBlip] = []
    var playerX: Float = 0
    var playerZ: Float = 0
    var playerYaw: Float = 0
    var paused = false
    var buyOpen = false
    var captured = false
    var loading = true
    // Aim training
    var aimScore = 0
    var aimTimeLeft = 60
    var aimHits = 0
    var aimShots = 0
    var aimCountdown = 0
    var aimResult: AimLabResult?

    func set<T: Equatable>(_ keyPath: ReferenceWritableKeyPath<HUDModel, T>, _ value: T) {
        if self[keyPath: keyPath] != value { self[keyPath: keyPath] = value }
    }
}
