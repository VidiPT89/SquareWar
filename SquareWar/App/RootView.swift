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
    var isAvailable: Bool { self == .freeTraining || self == .aimLab }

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

    var defaultMap: MapID { self == .aimLab ? .aimRange : .sandstoneCitadel }
}

struct GameConfig: Hashable {
    var mode: GameMode
    var map: MapID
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
