//
//  KillStreaks.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation

/// A short call-out over the crosshair after quick kills: double, triple, quad, rampage, or an ace
/// when the player alone took down the whole enemy team in one round.
struct StreakBanner: Equatable {
    var id: Int
    var key: String
    var count: Int
    var headshot: Bool
    var time: Double
}

extension GameSession {
    /// Kills closer together than this chain into a multi-kill.
    static let multiKillWindow: Double = 4

    /// Called for each enemy the player takes down. Chains kills, shows the call-out and pays a little experience.
    func notePlayerKill(headshot: Bool) {
        killMarkerTimer = 1
        streakCount = clock - lastPlayerKill <= Self.multiKillWindow ? streakCount + 1 : 1
        lastPlayerKill = clock
        var key: String?
        var bonus = 0
        switch streakCount {
        case 2: key = "streak.double"; bonus = 5
        case 3: key = "streak.triple"; bonus = 10
        case 4: key = "streak.quad"; bonus = 15
        case 5...: key = "streak.rampage"; bonus = 20
        default: break
        }
        if isRoundBased && !isNetClient {
            let enemies = bots.indices.filter { hostile(.player, .bot($0)) }
            if enemies.count >= 3 && playerLine.roundKills >= enemies.count && !enemies.contains(where: { bots[$0].alive }) {
                key = "streak.ace"
                bonus = 30
            }
        }
        guard let key else { return }
        // On a network client the host keeps the score and the experience.
        if hasMatch && !isNetClient { matchXP += bonus }
        streakSerial += 1
        streakBanner = StreakBanner(id: streakSerial, key: key, count: streakCount, headshot: headshot, time: clock)
        audio.play(.streak, volume: key == "streak.ace" ? 0.8 : 0.6)
    }

    /// Plays a heartbeat while the player is badly hurt, faster as health drops.
    func updateHeartbeat(_ dt: Float) {
        guard !dead, !config.spectator, health > 0, health <= Self.lowHealth, settings.lowHealthWarning else {
            heartbeatTimer = 0
            return
        }
        heartbeatTimer -= dt
        if heartbeatTimer <= 0 {
            heartbeatTimer = 0.55 + 0.4 * health / Self.lowHealth
            audio.play(.heartbeat, volume: 0.55)
        }
    }

    /// Health at or under which the screen edges pulse red and the heartbeat starts.
    static let lowHealth: Float = 25
}
