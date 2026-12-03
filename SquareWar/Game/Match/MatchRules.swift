//
//  MatchRules.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import SwiftUI

extension Team {
    var opposite: Team { self == .terrorist ? .counterTerrorist : .terrorist }
    /// Faction name shown in the interface.
    var titleKey: String { self == .terrorist ? "team.attackers" : "team.defenders" }
    var shortKey: String { self == .terrorist ? "team.attackers.short" : "team.defenders.short" }
    var color: Color { self == .terrorist ? Palette.terrorist : Palette.counterTerrorist }
    var startPistol: WeaponID { self == .terrorist ? .glock : .usp }
    var symbol: String { self == .terrorist ? "flame.fill" : "shield.lefthalf.filled" }
}

/// Who did something in a match: the local player, a bot, or a player on another device.
enum Combatant: Hashable {
    case player
    case bot(Int)
}

/// Kills, deaths and the rest of a scoreboard line.
struct Scoreline: Equatable {
    var kills = 0
    var deaths = 0
    var assists = 0
    var mvps = 0
    var score = 0
    var roundKills = 0
    var damage = 0
}

enum RoundPhase: Equatable {
    case freeze, live, ended, matchOver
}

enum RoundEndReason: String, Equatable {
    case eliminated, bombExploded, bombDefused, timeExpired, hostagesRescued, killLimit, armsRaceWon, hillHeld, flagsCaptured, wavesSurvived, squadDown, vipEscaped, vipDown

    var titleKey: String { "round.reason.\(rawValue)" }
}

enum TeamChoice: String, CaseIterable, Identifiable, Hashable {
    case auto, attackers, defenders
    var id: String { rawValue }
    var titleKey: String { "play.team.\(rawValue)" }
}

enum MatchLength: String, CaseIterable, Identifiable, Hashable {
    case short, long
    var id: String { rawValue }
    var titleKey: String { "play.length.\(rawValue)" }
    var maxRounds: Int { self == .short ? 16 : 30 }
    var roundsToWin: Int { maxRounds / 2 + 1 }
    var halftime: Int { maxRounds / 2 }
}

/// Every number of the round rules and the economy, in one place.
nonisolated enum MatchRules {
    static let startMoney = 800
    static let friendlyFireScale: Float = 0.5
    /// Escort: seconds the escorted soldier must stay on a site to win the round.
    static let vipExtractTime: Float = 4
    /// Overtime: halves of three rounds, each team starting every half with this much money.
    static let overtimeHalf = 3
    static let overtimeMoney = 10_000
    static let maxMoney = 16_000
    static let roundWinReward = 3_250
    static let bombWinReward = 3_500
    static let lossLadder = [1_400, 1_900, 2_400, 2_900, 3_400]
    static let plantTeamBonus = 300
    static let hostageRescueReward = 1_000
    static let hostageKillPenalty = 1_300

    static let freezeTime: Float = 5
    static let roundTime: Float = 115
    static let buyTime: Float = 15
    static let roundEndDelay: Float = 5
    static let plantTime: Float = 3.2
    static let bombTimer: Float = 35
    static let defuseTime: Float = 10
    static let defuseKitTime: Float = 5

    static let deathmatchTime: Float = 600
    static let deathmatchKillLimit = 50
    /// Length of King of the Hill and free for all matches.
    static let flagCapturesToWin = 3
    static let flagReturnTime: Float = 20
    static let flagTouch: Float = 1.4
    static let survivalWaves = 10
    static let survivalMaxEnemies = 12
    static let survivalFirstBreak: Float = 8
    static let survivalBreak: Float = 14
    static let survivalWaveReward = 1_500
    /// Grenades one soldier can carry in all.
    static let maxGrenades = 4
    static let shortMatchTime: Float = 480
    static let freeForAllKillLimit = 25
    static let hillPointsToWin: Float = 150
    /// Seconds before the hill moves to the next zone.
    static let hillMoveTime: Float = 60
    static let wingmanRoundTime: Float = 90
    static let respawnDelay: Float = 2
    static let spawnProtection: Float = 2

    /// Weapons of the arms race, one level per kill; the knife is the last.
    static let armsRaceLadder: [WeaponID] = [.ak47, .m4a1, .famas, .galil, .aug, .p90, .mp5, .m3, .xm1014, .scout, .awp, .m249, .deagle, .usp, .glock, .knife]

    /// Money for the losing team, growing with consecutive losses.
    static func lossBonus(streak: Int) -> Int {
        let index = min(max(streak, 1), lossLadder.count) - 1
        return lossLadder[index]
    }

    static func winReward(reason: RoundEndReason) -> Int {
        reason == .bombExploded ? bombWinReward : roundWinReward
    }

    static func clamp(_ money: Int) -> Int { min(maxMoney, max(0, money)) }

    /// Money for a kill with a weapon (knife 1500, heavy sniper 100, SMG 600, shotgun 900, the rest 300).
    static func killReward(_ weapon: WeaponID) -> Int {
        let spec = weapon.spec
        switch spec.category {
        case .knife: return 1_500
        case .smg: return 600
        case .shotgun: return 900
        case .grenade, .objective: return 300
        default: return weapon == .awp ? 100 : 300
        }
    }

    /// The winner of a round, or nil while it goes on.
    // swiftlint:disable:next function_parameter_count
    static func roundWinner(mode: GameMode, attackersAlive: Int, defendersAlive: Int, timeLeft: Float,
                            bombPlanted: Bool, bombExploded: Bool, bombDefused: Bool,
                            hostagesLeft: Int, hostagesRescued: Int) -> (Team, RoundEndReason)? {
        if bombExploded { return (.terrorist, .bombExploded) }
        if bombDefused { return (.counterTerrorist, .bombDefused) }
        if mode == .hostageRescue && hostagesLeft == 0 && hostagesRescued > 0 { return (.counterTerrorist, .hostagesRescued) }
        if defendersAlive == 0 { return (.terrorist, .eliminated) }
        if attackersAlive == 0 && !bombPlanted { return (.counterTerrorist, .eliminated) }
        if timeLeft <= 0 && !bombPlanted {
            return mode == .hostageRescue ? (.terrorist, .timeExpired) : (.counterTerrorist, .timeExpired)
        }
        return nil
    }
}

/// The state of a round-based or timed match.
struct MatchState {
    var phase: RoundPhase = .freeze
    var round = 1
    /// Rounds won by each side of the player: index 0 is the player's squad.
    var squadScore = [0, 0]
    /// The team each squad plays on this half.
    var squadTeam: [Team] = [.terrorist, .counterTerrorist]
    var lossStreak: [Team: Int] = [.terrorist: 0, .counterTerrorist: 0]
    var phaseTimer: Float = MatchRules.freezeTime
    var roundTimeLeft: Float = MatchRules.roundTime
    var buyTimeLeft: Float = MatchRules.freezeTime + MatchRules.buyTime
    var lastWinner: Team?
    var lastReason: RoundEndReason?
    var mvp: Combatant?
    var teamKills: [Team: Int] = [.terrorist: 0, .counterTerrorist: 0]
    /// King of the Hill: seconds each team has held the hill alone.
    var hillPoints: [Team: Float] = [.terrorist: 0, .counterTerrorist: 0]
    /// Capture the flag: flags each team brought home.
    var flagCaptures: [Team: Int] = [.terrorist: 0, .counterTerrorist: 0]
    /// Survival: the wave being fought (or the last one) and how many were cleared.
    var wave = 0
    var wavesCleared = 0
    var winnerSquad: Int?
    var switchedSides = false
    /// Overtime periods started after a draw in regulation (0 while in regulation).
    var overtime = 0

    func squad(of team: Team) -> Int { squadTeam[0] == team ? 0 : 1 }
    func score(of team: Team) -> Int { squadScore[squad(of: team)] }
}

/// Where the bomb is.
enum BombState: Equatable {
    case none
    case carried(Combatant)
    case dropped(Vec3)
    case planted(site: Int, position: Vec3)
    case defused(Vec3)
    case exploded

    var isPlanted: Bool {
        if case .planted = self { return true }
        return false
    }
}
