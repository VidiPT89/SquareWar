//
//  GameCenter.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import GameKit
import Observation
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

/// Signs the player in to Game Center and sends achievements and leaderboard scores.
/// Everything is also kept locally, so the game works the same without an account.
/// Observable so the main menu makes room for the access point when the sign-in finishes after it appeared.
@MainActor
@Observable
final class GameCenter {
    static let shared = GameCenter()

    /// Leaderboards set up in App Store Connect.
    enum Board: String, CaseIterable {
        /// Total experience earned.
        case experience = "sw.experience"
        /// Best Aim Lab score.
        case aimLab = "sw.aimlab"
        /// Lifetime kills in matches and training.
        case kills = "sw.kills"
    }

    @ObservationIgnored private var handlerSet = false
    private(set) var isSignedIn = false

    /// The App Store Connect identifier of an achievement.
    nonisolated static func identifier(_ achievement: Achievement) -> String { "sw.\(achievement.rawValue)" }

    /// Unit tests run inside the app; they must not open the Game Center sign-in.
    private var isTesting: Bool { ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil }

    /// Asks Game Center for the player once per launch. The system shows its banner, or hands back a
    /// sign-in screen that is shown over the app. If the player signs in later in Settings, GameKit calls
    /// the handler again by itself.
    func signIn() {
        guard !handlerSet, !isTesting else { return }
        handlerSet = true
        GKLocalPlayer.local.authenticateHandler = { viewController, _ in
            let screen = viewController
            Task { @MainActor in
                let service = GameCenter.shared
                if let screen { service.present(screen) }
                service.isSignedIn = GKLocalPlayer.local.isAuthenticated
                if service.isSignedIn { service.syncAll() }
                service.updateAccessPoint()
            }
        }
    }

    // MARK: Access point

    private var wantsAccessPoint = false

    /// Shows the Game Center button in the corner of the menus, never during a match.
    func showAccessPoint(_ show: Bool) {
        wantsAccessPoint = show
        updateAccessPoint()
    }

    private func updateAccessPoint() {
        guard !isTesting else { return }
        GKAccessPoint.shared.location = .topTrailing
        GKAccessPoint.shared.showHighlights = false
        GKAccessPoint.shared.isActive = wantsAccessPoint && isSignedIn
    }

    // MARK: Reporting

    func report(_ achievement: Achievement) {
        guard isSignedIn else { return }
        let a = GKAchievement(identifier: Self.identifier(achievement))
        a.percentComplete = 100
        a.showsCompletionBanner = true
        GKAchievement.report([a]) { _ in }
    }

    func submit(_ value: Int, to board: Board) {
        guard isSignedIn, value > 0 else { return }
        GKLeaderboard.submitScore(value, context: 0, player: GKLocalPlayer.local, leaderboardIDs: [board.rawValue]) { _ in }
    }

    /// Sends what was earned while signed out, or before Game Center was added.
    private func syncAll() {
        let progress = Progression.shared
        let earned = Achievement.allCases.filter(progress.isUnlocked).map { achievement in
            let a = GKAchievement(identifier: Self.identifier(achievement))
            a.percentComplete = 100
            a.showsCompletionBanner = false
            return a
        }
        if !earned.isEmpty { GKAchievement.report(earned) { _ in } }
        submit(progress.data.xp, to: .experience)
        let stats = StatsStore.shared.stats
        submit(stats.aimBestScore, to: .aimLab)
        submit(stats.kills, to: .kills)
    }

    // MARK: Presenting

    private func present(_ screen: Any) {
        #if canImport(UIKit)
        guard let viewController = screen as? UIViewController else { return }
        let scene = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        guard var top = scene?.keyWindow?.rootViewController else { return }
        while let presented = top.presentedViewController { top = presented }
        top.present(viewController, animated: true)
        #else
        guard let viewController = screen as? NSViewController else { return }
        guard let host = (NSApp.keyWindow ?? NSApp.windows.first)?.contentViewController else { return }
        host.presentAsSheet(viewController)
        #endif
    }
}
