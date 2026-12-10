//
//  RootView.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI
import Observation

enum GameMode: String, CaseIterable, Identifiable, Hashable {
    case freeTraining, aimLab, bombDefusal, hostageRescue, escort, wingman, teamDeathmatch, kingOfTheHill, captureTheFlag, freeForAll, armsRace, survival

    var id: String { rawValue }
    var titleKey: LocalizedStringKey { LocalizedStringKey("mode." + rawValue) }
    var detailKey: LocalizedStringKey { LocalizedStringKey("mode." + rawValue + ".detail") }
    var isAvailable: Bool { true }
    /// Modes with teams and bots.
    var hasBots: Bool { isRoundBased || respawnsInMatch || self == .survival }
    /// Two sides fighting each other; in free for all everyone fights everyone.
    var hasTeams: Bool { hasBots && self != .freeForAll }
    var isRoundBased: Bool { self == .bombDefusal || self == .hostageRescue || self == .escort || self == .wingman }
    /// Round modes fought over the two sites: bomb rounds and escort.
    var hasSites: Bool { hasBomb || self == .escort }
    /// Modes played with the bomb and its sites.
    var hasBomb: Bool { self == .bombDefusal || self == .wingman }
    var usesEconomy: Bool { isRoundBased || self == .survival }
    /// Match modes where the dead come back after a short wait.
    var respawnsInMatch: Bool { self == .teamDeathmatch || self == .kingOfTheHill || self == .captureTheFlag || self == .freeForAll || self == .armsRace }
    /// Respawn modes where everyone starts with a rifle and can buy freely.
    var givesLoadout: Bool { self == .teamDeathmatch || self == .kingOfTheHill || self == .captureTheFlag || self == .freeForAll }
    /// The player's side picks no team: everyone plays together against the bots.
    var squadOnly: Bool { self == .survival }
    var respawns: Bool { respawnsInMatch || self == .freeTraining || self == .aimLab }
    /// Maps this mode can be played on.
    var maps: [MapID] {
        switch self {
        case .aimLab: [.aimRange]
        case .freeTraining: MapID.allCases.filter { $0 != .aimRange }
        case .bombDefusal, .wingman: [.sandstoneCitadel, .frostbyteStation, .harbor17, .jungleRuins, .metroLine, .millbrookVillage, .reactorPlant, .skylineRooftops]
        case .hostageRescue: [.blocktownOffice]
        case .escort: [.sandstoneCitadel, .frostbyteStation, .harbor17, .jungleRuins, .millbrookVillage, .reactorPlant]
        case .kingOfTheHill: [.pixelArena, .sandstoneCitadel, .frostbyteStation, .harbor17, .jungleRuins, .metroLine, .millbrookVillage, .reactorPlant, .skylineRooftops]
        case .captureTheFlag: [.pixelArena, .sandstoneCitadel, .frostbyteStation, .harbor17, .jungleRuins, .millbrookVillage, .reactorPlant, .skylineRooftops]
        case .teamDeathmatch, .freeForAll, .armsRace, .survival: [.pixelArena, .sandstoneCitadel, .frostbyteStation, .harbor17, .jungleRuins, .blocktownOffice, .metroLine, .millbrookVillage, .reactorPlant, .skylineRooftops]
        }
    }

    var symbol: String {
        switch self {
        case .freeTraining: "scope"
        case .aimLab: "target"
        case .bombDefusal: "burst.fill"
        case .hostageRescue: "person.2.fill"
        case .escort: "figure.walk.motion"
        case .wingman: "person.2.wave.2.fill"
        case .teamDeathmatch: "person.3.sequence.fill"
        case .kingOfTheHill: "crown.fill"
        case .freeForAll: "person.crop.circle.badge.xmark"
        case .armsRace: "arrow.triangle.2.circlepath"
        case .captureTheFlag: "flag.2.crossed.fill"
        case .survival: "shield.righthalf.filled"
        }
    }

    var defaultMap: MapID { maps.first ?? .sandstoneCitadel }
}

struct GameConfig: Hashable {
    var mode: GameMode
    var map: MapID
    var team: TeamChoice = .auto
    var botsPerTeam = 5
    var difficulty: BotDifficulty = .normal
    var length: MatchLength = .short
    var mission: MissionID?
    var network: NetworkRole?
    /// A chapter of the campaign, with its own length and goals.
    var campaign: CampaignChapter? = nil
    /// Watching a network match that was already running, without a soldier.
    var spectator = false
    /// A map made in the editor: played on, or edited when `editing` is set.
    var customMap: UUID? = nil
    var editing = false
    /// Fixes the match's randomness (tests).
    var seed: UInt64? = nil
}

enum AppScreen: Equatable {
    case splash, menu, game(GameConfig)
}

/// Which screen is showing: splash, menus or a match.
@Observable
final class AppRouter {
    var screen: AppScreen = .splash

    func showMenu() { withAnimation(.easeInOut(duration: 0.6)) { screen = .menu } }
    func replaySplash() { withAnimation(.easeInOut(duration: 0.4)) { screen = .splash } }
    func start(_ config: GameConfig) {
        LastMatch.remember(config)
        withAnimation(.easeInOut(duration: 0.45)) { screen = .game(config) }
    }
}

/// The last quick match started from the Play menu, so the main menu can offer it again in one click.
enum LastMatch {
    private static let key = "lastMatch"

    /// Only plain offline matches are kept: campaign, lessons, the editor, custom maps and network play have their own screens.
    static func remember(_ config: GameConfig) {
        guard config.network == nil, config.campaign == nil, config.mission == nil, config.customMap == nil,
              !config.spectator, !config.editing, config.seed == nil, config.mode != .aimLab else { return }
        let value = [config.mode.rawValue, config.map.rawValue, config.team.rawValue, String(config.botsPerTeam),
                     config.difficulty.rawValue, config.length.rawValue]
        UserDefaults.standard.set(value, forKey: key)
    }

    static var config: GameConfig? {
        guard let v = UserDefaults.standard.stringArray(forKey: key), v.count == 6,
              let mode = GameMode(rawValue: v[0]), let map = MapID(rawValue: v[1]), mode.maps.contains(map) else { return nil }
        return GameConfig(mode: mode, map: map, team: TeamChoice(rawValue: v[2]) ?? .auto,
                          botsPerTeam: min(5, max(mode == .freeForAll ? 2 : 1, Int(v[3]) ?? 5)),
                          difficulty: BotDifficulty(rawValue: v[4]) ?? .normal,
                          length: MatchLength(rawValue: v[5]) ?? .short)
    }

    static func forget() { UserDefaults.standard.removeObject(forKey: key) }
}

struct RootView: View {
    @Environment(AppRouter.self) private var router

    var body: some View {
        ZStack {
            switch router.screen {
            case .splash:
                SplashView { router.showMenu() }
                    .transition(.asymmetric(insertion: .opacity, removal: .opacity.combined(with: .scale(scale: 1.08))))
            case .menu:
                MainMenuView()
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
            case .game(let config):
                GameView(config: config)
                    .transition(.opacity)
            }
        }
        .background(Palette.ink)
    }
}
