//
//  Campaign.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation

/// Operation Broken Blocks: ten chapters of the Sentinel Force against the Shadow Unit.
/// Each chapter is a match with its own map, mode, difficulty and length, a briefing,
/// radio lines from command and three stars: winning, then two chapter goals.
enum CampaignChapter: String, CaseIterable, Identifiable, Hashable {
    case firstContact, desertStrike, frozenEcho, silentOffice, harborLockdown
    case undergroundSignal, lostTerritory, blackReactor, aboveTheCity, finalSquare

    var id: String { rawValue }
    var number: Int { (Self.allCases.firstIndex(of: self) ?? 0) + 1 }
    var titleKey: String { "campaign.\(rawValue)" }
    var briefingKey: String { "campaign.\(rawValue).briefing" }
    var radioKey: String { "campaign.\(rawValue).radio" }
    var outroKey: String { "campaign.\(rawValue).outro" }

    var previous: CampaignChapter? { number > 1 ? Self.allCases[number - 2] : nil }

    var map: MapID {
        switch self {
        case .firstContact: .pixelArena
        case .desertStrike, .aboveTheCity: .sandstoneCitadel
        case .frozenEcho, .blackReactor: .frostbyteStation
        case .silentOffice: .blocktownOffice
        case .harborLockdown, .finalSquare: .harbor17
        case .undergroundSignal, .lostTerritory: .jungleRuins
        }
    }

    var mode: GameMode {
        switch self {
        case .firstContact: .teamDeathmatch
        case .desertStrike, .harborLockdown, .finalSquare: .bombDefusal
        case .frozenEcho: .kingOfTheHill
        case .silentOffice: .hostageRescue
        case .undergroundSignal: .escort
        case .lostTerritory: .captureTheFlag
        case .blackReactor: .survival
        case .aboveTheCity: .wingman
        }
    }

    var difficulty: BotDifficulty {
        switch self {
        case .firstContact: .beginner
        case .desertStrike, .frozenEcho: .easy
        case .silentOffice, .harborLockdown, .undergroundSignal, .lostTerritory, .blackReactor: .normal
        case .aboveTheCity: .hard
        case .finalSquare: .expert
        }
    }

    var botsPerTeam: Int {
        switch self {
        case .firstContact, .blackReactor: 3
        case .harborLockdown, .finalSquare: 5
        default: 4
        }
    }

    /// Rounds of the round-based chapters: shorter than a full match.
    var rounds: Int? {
        switch self {
        case .desertStrike, .silentOffice, .harborLockdown, .undergroundSignal: 6
        case .aboveTheCity, .finalSquare: 8
        default: nil
        }
    }

    /// Survival chapters hold fewer waves than the full mode.
    var waves: Int? { self == .blackReactor ? 6 : nil }

    /// The second and third stars.
    var goals: [CampaignGoal] {
        switch self {
        case .firstContact: [.kills(8), .maxDeaths(3)]
        case .desertStrike: [.kills(8), .headshots(3)]
        case .frozenEcho: [.kills(10), .maxDeaths(4)]
        case .silentOffice: [.hostages(2), .maxDeaths(3)]
        case .harborLockdown: [.kills(10), .defuses(1)]
        case .undergroundSignal: [.kills(8), .headshots(4)]
        case .lostTerritory: [.kills(12), .knifeKills(1)]
        case .blackReactor: [.maxDeaths(2), .headshots(10)]
        case .aboveTheCity: [.kills(8), .maxDeaths(4)]
        case .finalSquare: [.kills(15), .maxDeaths(5)]
        }
    }

    /// The match for this chapter. `level` moves the bots one step easier or harder.
    func config(level: CampaignLevel = .standard) -> GameConfig {
        let all = BotDifficulty.allCases
        let base = all.firstIndex(of: difficulty) ?? 2
        let index = min(all.count - 1, max(0, base + level.offset))
        return GameConfig(mode: mode, map: map, team: .defenders, botsPerTeam: botsPerTeam, difficulty: all[index], length: .short, campaign: self)
    }
}

/// How hard the player wants a chapter: the bots one level easier, as planned, or one level harder.
enum CampaignLevel: Int, CaseIterable, Identifiable {
    case recruit = -1, standard = 0, elite = 1
    var id: Int { rawValue }
    var offset: Int { rawValue }
    var titleKey: String {
        switch self {
        case .recruit: "campaign.level.recruit"
        case .standard: "campaign.level.standard"
        case .elite: "campaign.level.elite"
        }
    }
}

/// A chapter goal, checked when the match ends.
enum CampaignGoal: Hashable {
    case kills(Int), headshots(Int), maxDeaths(Int), knifeKills(Int), defuses(Int), hostages(Int)

    var text: String {
        switch self {
        case .kills(let n): L10n.format("campaign.goal.kills", n)
        case .headshots(let n): L10n.format("campaign.goal.headshots", n)
        case .maxDeaths(let n): L10n.format("campaign.goal.maxDeaths", n)
        case .knifeKills(let n): L10n.format("campaign.goal.knifeKills", n)
        case .defuses(let n): L10n.format("campaign.goal.defuses", n)
        case .hostages(let n): L10n.format("campaign.goal.hostages", n)
        }
    }

    func met(by tally: CampaignTally, deaths: Int, kills: Int) -> Bool {
        switch self {
        case .kills(let n): kills >= n
        case .headshots(let n): tally.headshots >= n
        case .maxDeaths(let n): deaths <= n
        case .knifeKills(let n): tally.knifeKills >= n
        case .defuses(let n): tally.defuses >= n
        case .hostages(let n): tally.hostages >= n
        }
    }
}

/// What the player did in a campaign match, counted from the game events.
struct CampaignTally: Equatable {
    var headshots = 0
    var knifeKills = 0
    var defuses = 0
    var hostages = 0

    mutating func count(_ event: GameEvent) {
        switch event {
        case .kill(let weapon, let headshot, _, _):
            if headshot { headshots += 1 }
            if weapon.spec.category == .knife { knifeKills += 1 }
        case .bombDefused: defuses += 1
        case .hostageRescued: hostages += 1
        default: break
        }
    }
}

/// One line of the end-of-match campaign summary.
struct CampaignGoalLine: Equatable {
    var text: String
    var met: Bool
}

extension GameSession {
    /// Command speaks when a chapter starts.
    func announceChapter() {
        guard let chapter = config.campaign else { return }
        addChat(L10n.string(chapter.radioKey), sender: L10n.string("campaign.command"), team: playerTeam)
    }

    /// Scores the chapter, saves its stars and returns the summary lines for the result screen.
    func finishChapter(won: Bool) -> (stars: Int, lines: [CampaignGoalLine])? {
        guard let chapter = config.campaign else { return nil }
        var lines = [CampaignGoalLine(text: L10n.string("campaign.goal.win"), met: won)]
        for goal in chapter.goals {
            lines.append(CampaignGoalLine(text: goal.text, met: won && goal.met(by: campaignTally, deaths: playerLine.deaths, kills: playerLine.kills)))
        }
        let stars = lines.filter(\.met).count
        if won { Progression.shared.completeChapter(chapter, stars: stars) }
        return (stars, lines)
    }
}
