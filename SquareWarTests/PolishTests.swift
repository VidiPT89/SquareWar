//
//  PolishTests.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Testing
import Foundation
@testable import SquareWar

/// Multi-kill call-outs, the low health warning, mode names and the "play again" memory.
@MainActor
struct PolishTests {
    private func trainingSession() -> GameSession {
        GameSession(config: GameConfig(mode: .freeTraining, map: .pixelArena), world: MapLibrary.make(.pixelArena))
    }

    @Test func quickKillsChainIntoCallOuts() {
        let session = trainingSession()
        defer { session.shutdown() }
        session.notePlayerKill(headshot: false)
        #expect(session.streakBanner == nil)
        #expect(session.killMarkerTimer == 1)
        session.updateHUD(dt: 0.2)
        #expect(session.hud.killMarker == (AppSettings.shared.showHitMarker ? 1 : 0))
        session.clock += 1.5
        session.notePlayerKill(headshot: true)
        #expect(session.streakBanner?.key == "streak.double")
        #expect(session.streakBanner?.headshot == true)
        session.clock += 2
        session.notePlayerKill(headshot: false)
        #expect(session.streakBanner?.key == "streak.triple")
        // After a pause the chain starts again.
        session.clock += GameSession.multiKillWindow + 1
        session.notePlayerKill(headshot: false)
        #expect(session.streakCount == 1)
    }

    @Test func callOutShowsOnTheHUDForAMoment() {
        let session = trainingSession()
        defer { session.shutdown() }
        session.notePlayerKill(headshot: false)
        session.clock += 0.5
        session.notePlayerKill(headshot: false)
        session.updateHUD(dt: 0.2)
        #expect(session.hud.streak?.key == (AppSettings.shared.showStreaks ? "streak.double" : nil))
        session.clock += 3
        session.updateHUD(dt: 0.2)
        #expect(session.hud.streak == nil)
    }

    @Test func lowHealthWarningFollowsHealth() {
        let session = trainingSession()
        defer { session.shutdown() }
        session.health = 100
        session.updateHUD(dt: 0.2)
        #expect(session.hud.lowHealth == false)
        session.health = 12
        session.updateHUD(dt: 0.2)
        #expect(session.hud.lowHealth == AppSettings.shared.lowHealthWarning)
    }

    /// Mode names are looked up by their plain key; an interpolated key once showed "mode.bombDefusal" on screen.
    @Test func everyModeHasATranslatedName() {
        for mode in GameMode.allCases {
            #expect(L10n.string("mode." + mode.rawValue) != "mode." + mode.rawValue, "\(mode)")
            #expect(L10n.string("mode." + mode.rawValue + ".detail") != "mode." + mode.rawValue + ".detail", "\(mode)")
        }
        for key in ["streak.double", "streak.triple", "streak.quad", "streak.rampage", "streak.ace", "menu.playAgain", "hud.headshot"] {
            #expect(L10n.string(key) != key, "\(key)")
        }
    }

    @Test func playAgainKeepsOnlyPlainOfflineMatches() {
        let key = "lastMatch"
        let saved = UserDefaults.standard.object(forKey: key)
        defer {
            if let saved { UserDefaults.standard.set(saved, forKey: key) } else { UserDefaults.standard.removeObject(forKey: key) }
        }
        LastMatch.forget()
        LastMatch.remember(GameConfig(mode: .wingman, map: .harbor17, team: .defenders, botsPerTeam: 1, difficulty: .hard, length: .long))
        let config = LastMatch.config
        #expect(config?.mode == .wingman)
        #expect(config?.map == .harbor17)
        #expect(config?.team == .defenders)
        #expect(config?.botsPerTeam == 1)
        #expect(config?.difficulty == .hard)
        #expect(config?.length == .long)
        // Network, campaign and editor matches are not remembered.
        LastMatch.remember(GameConfig(mode: .teamDeathmatch, map: .pixelArena, network: .host))
        LastMatch.remember(GameConfig(mode: .freeTraining, map: .pixelArena, customMap: UUID(), editing: true))
        #expect(LastMatch.config?.mode == .wingman)
    }
}
