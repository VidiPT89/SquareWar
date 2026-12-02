//
//  RootView.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI
import Observation

enum GameMode: String, CaseIterable, Identifiable, Hashable {
    case freeTraining, aimLab, bombDefusal, hostageRescue, teamDeathmatch, armsRace

    var id: String { rawValue }
    var titleKey: LocalizedStringKey { LocalizedStringKey("mode.\(rawValue)") }
    var detailKey: LocalizedStringKey { LocalizedStringKey("mode.\(rawValue).detail") }
    var isAvailable: Bool { true }
    /// Modes with teams and bots.
    var hasBots: Bool { self == .bombDefusal || self == .hostageRescue || self == .teamDeathmatch || self == .armsRace }
    var isRoundBased: Bool { self == .bombDefusal || self == .hostageRescue }
    var usesEconomy: Bool { isRoundBased }
    var respawns: Bool { self == .teamDeathmatch || self == .armsRace || self == .freeTraining || self == .aimLab }
    /// Maps this mode can be played on.
    var maps: [MapID] {
        switch self {
        case .aimLab: [.aimRange]
        case .freeTraining: MapID.allCases.filter { $0 != .aimRange }
        case .bombDefusal: [.sandstoneCitadel, .frostbyteStation, .harbor17, .jungleRuins]
        case .hostageRescue: [.blocktownOffice]
        case .teamDeathmatch, .armsRace: [.pixelArena, .sandstoneCitadel, .frostbyteStation, .harbor17, .jungleRuins, .blocktownOffice]
        }
    }

    var symbol: String {
        switch self {
        case .freeTraining: "scope"
        case .aimLab: "target"
        case .bombDefusal: "burst.fill"
        case .hostageRescue: "person.2.fill"
        case .teamDeathmatch: "person.3.sequence.fill"
        case .armsRace: "arrow.triangle.2.circlepath"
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
    func start(_ config: GameConfig) { withAnimation(.easeInOut(duration: 0.45)) { screen = .game(config) } }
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
