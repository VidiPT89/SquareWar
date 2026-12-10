//
//  HUDModel.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI
import Observation

/// Escort: who is being escorted, whether it is the player, and how far the nearest site is.
struct EscortStatus: Equatable {
    var vipName: String
    var youAreVIP: Bool
    var alive: Bool
    var metresToSite: Int
    /// The player's team is the one escorting.
    var escorting: Bool
    /// How far the hold on a site has gone, 0...1.
    var extract: Double = 0
}

/// The hill in King of the Hill, as the HUD shows it.
struct HillStatus: Equatable {
    enum Holder: Equatable { case nobody, us, them, contested }
    var label: String
    var holder: Holder
    var movesIn: Int
    var distance: Int
    var x: Float
    var z: Float
    var radius: Float
}

/// Who killed the player, shown while the camera turns to them.
struct KillCamInfo: Equatable {
    var name: String
    var weapon: WeaponID
    var health: Int
    var headshot: Bool
    var distance: Int
}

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

/// An enemy sound shown around the crosshair, for players who cannot hear it.
struct SoundCue: Identifiable, Equatable {
    enum Kind: Equatable { case step, shot, blast }
    let id: Int
    var kind: Kind
    /// Direction relative to where the player looks, in radians, clockwise from straight ahead.
    var angle: Double
    var strength: Double
}

struct DamageEntry: Identifiable, Equatable {
    let id = UUID()
    var amount: Int
    var zoneKey: String
    var headshot: Bool
    var time: Double
}

/// A named place on the compass strip: a bomb site, the hill or a flag.
struct CompassMark: Equatable {
    enum Kind: Equatable { case site, hill, ourFlag, theirFlag }
    var label: String
    /// Direction from the player, in radians clockwise from north (-z).
    var bearing: Float
    var kind: Kind
}

struct RadarBlip: Equatable {
    var x: Float
    var z: Float
    var terrorist: Bool
    var bomb = false
    var flag = false
    var teammate = false
    var height: Float = 0
}

struct ChatEntry: Identifiable, Equatable {
    let id = UUID()
    var sender: String?
    var text: String
    var team: Team
    var time: Double
}

struct MoneyPopup: Identifiable, Equatable {
    let id = UUID()
    var amount: Int
    var reasonKey: String
    var time: Double
}

struct ScoreRow: Identifiable, Equatable {
    var id: Int
    var name: String
    var team: Team
    var line: Scoreline
    var alive: Bool
    var money: Int?
    var isPlayer: Bool
    var bomb: Bool
    /// Network round trip in milliseconds, shown only in network matches.
    var ping: Int? = nil
}

struct RoundBanner: Equatable {
    var winner: Team
    var reasonKey: String
    var mvp: String?
    var playerWon: Bool
}

struct MatchResult: Equatable {
    var won: Bool
    var draw: Bool
    var scoreUs: Int
    var scoreThem: Int
    var mvpName: String
    var kills: Int
    var deaths: Int
    var assists: Int
    var mvps: Int
    var xp: Int
    var levelUp: Bool
    var level: Int
    var reasonKey: String
    /// Campaign chapters: stars earned, each goal and whether it was met, and command's closing words.
    var campaignStars: Int? = nil
    var campaignLines: [CampaignGoalLine] = []
    var outroKey: String? = nil
    /// Replaces victory, defeat or draw (spectators).
    var titleKey: String? = nil
}

struct MissionStatus: Equatable {
    var titleKey: String
    var objective: String
    var progress: Double
    var done: Bool
    var failed: Bool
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
    /// The block under the crosshair is bright, so an adaptive crosshair turns dark.
    var aimOnBright = false
    var hitMarker: Double = 0
    var headshotMarker = false
    var killMarker: Double = 0
    var scoped = false
    var flash: Double = 0
    var damageFlash: Double = 0
    var damageAngle: Double?
    var soundCues: [SoundCue] = []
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
    var compassMarks: [CompassMark] = []
    var playerX: Float = 0
    var playerZ: Float = 0
    var playerYaw: Float = 0
    var paused = false
    var buyOpen = false
    var purchaseIssues: [String: String] = [:]
    var captured = false
    var loading = true
    // Match
    var mode: GameMode = .freeTraining
    var scoreT = 0
    var scoreCT = 0
    var round = 1
    /// The round is past regulation: overtime.
    var overtime = false
    var playerTeam: Team = .terrorist
    var aliveT = 0
    var aliveCT = 0
    var roundPhase: RoundPhase = .live
    var bombPlanted = false
    var hasBomb = false
    var armsRaceLevel = 0
    /// King of the Hill: who holds the hill and its label.
    var hill: HillStatus?
    var escort: EscortStatus?
    var flags: FlagStatus?
    var survival: SurvivalStatus?
    /// Free for all: the player's place by kills, 1 is first.
    var ffaPlace = 1
    var canBuy = true
    var roundBanner: RoundBanner?
    var matchResult: MatchResult?
    var scoreRows: [ScoreRow] = []
    var showScoreboard = false
    var spectating: String?
    var killCam: KillCamInfo?
    var streak: StreakBanner?
    var lowHealth = false
    var guideKey: String?
    var radioMenu: Int?
    var actionProgress: Double = 0
    var actionIsDefuse = false
    var chat: [ChatEntry] = []
    var moneyPopups: [MoneyPopup] = []
    var missionStatus: MissionStatus?
    var editor: EditorStatus?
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

/// Capture the flag: where both flags are, and how far the player is from the next stop
/// (the enemy flag, or home when carrying it).
struct FlagStatus: Equatable {
    enum State: Equatable { case home, taken, dropped, withYou }
    var ours: State
    var theirs: State
    var distance: Int
}

/// Survival: the wave, the enemies still up and the countdown of the break.
struct SurvivalStatus: Equatable {
    var wave: Int
    var waves: Int
    var enemies: Int
    var nextIn: Int
}
