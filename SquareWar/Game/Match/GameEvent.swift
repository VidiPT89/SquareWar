//
//  GameEvent.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation

/// Something the local player did or that happened to them. Missions, daily challenges,
/// achievements, XP and the training campaign all listen to these.
enum GameEvent: Equatable {
    case kill(weapon: WeaponID, headshot: Bool, wallbang: Bool)
    case death
    /// A training dummy taken down. Only the lessons count it: dummies give no challenge progress or achievements.
    case dummyKilled(headshot: Bool, wallbang: Bool)
    case shot(hit: Bool)
    case roundWon(pistolsOnly: Bool, aliveEnemiesAtClutch: Int)
    case roundLost
    /// A round won without the player dying in it.
    case flawlessRound
    case matchFinished(won: Bool, mode: GameMode, map: MapID, difficulty: BotDifficulty)
    case bombPlanted
    case bombDefused
    case hostageRescued
    case enemyFlashed
    case grenadeThrown(WeaponID)
    case grenadeHit(WeaponID)
    case bought(WeaponID)
    case boughtEquipment(Equipment)
    case jumped
    case crouchJumped
    case climbed
    case recoilBurst(hits: Int, shots: Int)
}
