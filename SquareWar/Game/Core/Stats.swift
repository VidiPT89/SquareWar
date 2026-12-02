//
//  Stats.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import Observation

/// Lifetime statistics, saved as JSON in Application Support.
struct PlayerStats: Codable, Equatable {
    var shots = 0
    var hits = 0
    var headshots = 0
    var kills = 0
    var damage = 0
    var wallbangs = 0
    var grenadesThrown = 0
    var glassBroken = 0
    var trainingSeconds: Double = 0
    var weaponKills: [String: Int] = [:]
    var weaponShots: [String: Int] = [:]
    var aimSessions = 0
    var aimBestScore = 0
    var aimBestAccuracy: Double = 0
    var aimReactionTotal: Double = 0
    var aimReactionSamples = 0

    var accuracy: Double { shots > 0 ? Double(hits) / Double(shots) : 0 }
    var headshotRate: Double { kills > 0 ? Double(headshots) / Double(kills) : 0 }
    var averageReaction: Double { aimReactionSamples > 0 ? aimReactionTotal / Double(aimReactionSamples) : 0 }
    var favouriteWeapon: String? {
        let source = weaponKills.isEmpty ? weaponShots : weaponKills
        return source.max { $0.value < $1.value }?.key
    }
}

@Observable
final class StatsStore {
    static let shared = StatsStore()

    private(set) var stats: PlayerStats

    private static var fileURL: URL? {
        guard let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        let folder = dir.appendingPathComponent("SquareWar", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("stats.json")
    }

    private init() {
        if let url = Self.fileURL, let data = try? Data(contentsOf: url), let decoded = try? JSONDecoder().decode(PlayerStats.self, from: data) {
            stats = decoded
        } else {
            stats = PlayerStats()
        }
    }

    func update(_ change: (inout PlayerStats) -> Void) {
        change(&stats)
    }

    func save() {
        guard let url = Self.fileURL, let data = try? JSONEncoder().encode(stats) else { return }
        try? data.write(to: url, options: .atomic)
    }

    func reset() {
        stats = PlayerStats()
        save()
    }
}
