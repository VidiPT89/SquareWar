//
//  Guides.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import GameController

/// One-time tips for the first matches: each appears once, when it becomes useful, and is never shown again.
enum Guide: String, CaseIterable {
    case buy, bomb, defuse, hostages, hill, scoreboard, radio, grenade

    /// The text key, with a touch variant where the keyboard key would make no sense.
    var key: String {
        #if os(iOS)
        if GCKeyboard.coalesced == nil, [.buy, .scoreboard, .radio, .grenade].contains(self) { return "guide.\(rawValue).touch" }
        #endif
        return "guide.\(rawValue)"
    }
}

/// Which tips the player has already seen, kept between launches.
enum GuideStore {
    private static let defaultsKey = "seenGuides"

    static var seen: Set<String> {
        get { Set(UserDefaults.standard.stringArray(forKey: defaultsKey) ?? []) }
        set {
            // Test matches must not use up the tips of whoever runs them.
            guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }
            UserDefaults.standard.set(Array(newValue).sorted(), forKey: defaultsKey)
        }
    }

    static func reset() { UserDefaults.standard.removeObject(forKey: defaultsKey) }
}

extension GameSession {
    /// Seconds each tip stays on screen.
    static let guideDuration: Float = 7

    func updateGuides(_ dt: Float) {
        guard hasMatch, mission == nil, !isNetClient, !matchOver else { guide = nil; return }
        if let current = guide {
            guideTimer -= dt
            if guideTimer <= 0 || guideDone(current) { guide = nil }
            return
        }
        guard !dead, let next = Guide.allCases.first(where: { !guidesSeen.contains($0.rawValue) && guideWanted($0) }) else { return }
        guide = next
        guideTimer = Self.guideDuration
        guidesSeen.insert(next.rawValue)
        GuideStore.seen = guidesSeen
    }

    /// When a tip is worth showing.
    private func guideWanted(_ g: Guide) -> Bool {
        switch g {
        case .buy: canBuyNow && !buyOpen
        case .bomb: hasBomb && !frozen
        case .defuse: playerTeam == .counterTerrorist && { if case .planted = bomb { true } else { false } }()
        case .hostages: mode == .hostageRescue && playerTeam == .counterTerrorist && !frozen
        case .hill: mode == .kingOfTheHill && !dead
        case .scoreboard: playerLine.kills + playerLine.deaths > 0
        case .radio: isRoundBased && !frozen && playerLine.kills + playerLine.deaths > 1
        case .grenade: (grenades.values.reduce(0, +)) > 0 && !frozen
        }
    }

    /// A tip goes away early once the player does what it says.
    private func guideDone(_ g: Guide) -> Bool {
        switch g {
        case .buy: buyOpen || !canBuyNow
        case .scoreboard: heldActions.contains(.scoreboard)
        case .grenade: currentSlot == 4
        case .bomb: !hasBomb || plantProgress > 0
        case .defuse: defuseProgress > 0
        case .hill: mode == .kingOfTheHill && isOnHill(body.position)
        default: false
        }
    }
}
