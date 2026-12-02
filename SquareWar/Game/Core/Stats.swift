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
    var matchesPlayed = 0
    var matchesWon = 0
    var deaths = 0
    var assists = 0
    var roundsWon = 0
    var bombsPlanted = 0
    var bombsDefused = 0
    var hostagesRescued = 0
    var modeWins: [String: Int] = [:]
    var modePlayed: [String: Int] = [:]
    var mapPlayed: [String: Int] = [:]

    var killDeathRatio: Double { deaths > 0 ? Double(kills) / Double(deaths) : Double(kills) }
    var winRate: Double { matchesPlayed > 0 ? Double(matchesWon) / Double(matchesPlayed) : 0 }

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func v<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T { (try? c.decodeIfPresent(T.self, forKey: key)) ?? fallback }
        shots = v(.shots, 0); hits = v(.hits, 0); headshots = v(.headshots, 0); kills = v(.kills, 0)
        damage = v(.damage, 0); wallbangs = v(.wallbangs, 0); grenadesThrown = v(.grenadesThrown, 0); glassBroken = v(.glassBroken, 0)
        trainingSeconds = v(.trainingSeconds, 0); weaponKills = v(.weaponKills, [:]); weaponShots = v(.weaponShots, [:])
        aimSessions = v(.aimSessions, 0); aimBestScore = v(.aimBestScore, 0); aimBestAccuracy = v(.aimBestAccuracy, 0)
        aimReactionTotal = v(.aimReactionTotal, 0); aimReactionSamples = v(.aimReactionSamples, 0)
        matchesPlayed = v(.matchesPlayed, 0); matchesWon = v(.matchesWon, 0); deaths = v(.deaths, 0); assists = v(.assists, 0)
        roundsWon = v(.roundsWon, 0); bombsPlanted = v(.bombsPlanted, 0); bombsDefused = v(.bombsDefused, 0)
        hostagesRescued = v(.hostagesRescued, 0); modeWins = v(.modeWins, [:]); modePlayed = v(.modePlayed, [:]); mapPlayed = v(.mapPlayed, [:])
    }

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
        GameCenter.shared.submit(stats.kills, to: .kills)
        GameCenter.shared.submit(stats.aimBestScore, to: .aimLab)
    }

    func reset() {
        stats = PlayerStats()
        save()
    }
}
