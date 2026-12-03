//
//  Cosmetics.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import simd

/// Something earned with levels and, for a few rare items, campaign stars. Looks only: nothing here changes play.
protocol Unlockable {
    var unlockLevel: Int { get }
    var starsNeeded: Int { get }
}

extension Unlockable {
    var starsNeeded: Int { 0 }
    func isOpen(level: Int, stars: Int) -> Bool { unlockLevel <= level && starsNeeded <= stars }
}

extension WeaponSkin: Unlockable {}
extension TeamStyle: Unlockable {}
extension SprayPattern: Unlockable {}

/// A finish for the knife: blade and handle colours of its own, separate from the gun finish.
enum KnifeFinish: String, CaseIterable, Codable, Identifiable, Unlockable {
    case factory, tiger, ocean, ember, jade, obsidian, ruby, sentinel

    var id: String { rawValue }
    var titleKey: String { "knife.\(rawValue)" }
    var unlockLevel: Int { [1, 7, 14, 20, 30, 40, 55, 1][KnifeFinish.allCases.firstIndex(of: self) ?? 0] }
    /// The Sentinel blade is the reward for every star of Operation Broken Blocks.
    var starsNeeded: Int { self == .sentinel ? CampaignChapter.allCases.count * 3 : 0 }

    /// Blade colours (stripes or a single tone) and the handle colour, or nil for the factory finish.
    var colors: (blade: [Vec3], handle: Vec3)? {
        switch self {
        case .factory: nil
        case .tiger: ([Vec3(0.95, 0.6, 0.15), Vec3(0.15, 0.1, 0.08)], Vec3(0.2, 0.14, 0.1))
        case .ocean: ([Vec3(0.2, 0.55, 0.85), Vec3(0.55, 0.85, 0.95)], Vec3(0.12, 0.2, 0.3))
        case .ember: ([Vec3(0.2, 0.1, 0.08), Vec3(1, 0.4, 0.05)], Vec3(0.12, 0.1, 0.1))
        case .jade: ([Vec3(0.3, 0.75, 0.5), Vec3(0.2, 0.55, 0.38)], Vec3(0.85, 0.75, 0.5))
        case .obsidian: ([Vec3(0.08, 0.08, 0.1), Vec3(0.25, 0.2, 0.35)], Vec3(0.05, 0.05, 0.06))
        case .ruby: ([Vec3(0.75, 0.08, 0.15), Vec3(0.95, 0.3, 0.35)], Vec3(0.9, 0.75, 0.35))
        case .sentinel: ([Vec3(1, 0.48, 0), Vec3(0.9, 0.63, 0)], Vec3(0.06, 0.06, 0.06))
        }
    }

    /// The colour of one box of the knife: blades take the stripes, everything else the handle.
    func color(base: Vec3, part: ModelBox.Part, block: Int) -> Vec3 {
        guard let c = colors else { return base }
        if part == .blade { return c.blade[block % c.blade.count] }
        return part == .body || part == .slide ? c.handle : base
    }
}

/// A small pixel picture shown next to the player's name.
enum PlayerAvatar: String, CaseIterable, Codable, Identifiable, Unlockable {
    case recruit, helmet, wolf, eagle, cube, fox, robot, ghost, crown, sentinel

    var id: String { rawValue }
    var titleKey: String { "avatar.\(rawValue)" }
    var unlockLevel: Int { [1, 2, 6, 11, 17, 23, 31, 42, 60, 1][PlayerAvatar.allCases.firstIndex(of: self) ?? 0] }
    var starsNeeded: Int { self == .sentinel ? 15 : 0 }

    /// Two colours: the first for "#", the second for "+".
    var colors: (Vec3, Vec3) {
        switch self {
        case .recruit: (Vec3(0.85, 0.7, 0.55), Vec3(0.3, 0.4, 0.25))
        case .helmet: (Vec3(0.35, 0.42, 0.3), Vec3(0.85, 0.7, 0.55))
        case .wolf: (Vec3(0.6, 0.62, 0.66), Vec3(0.95, 0.95, 0.95))
        case .eagle: (Vec3(0.45, 0.3, 0.18), Vec3(1, 0.8, 0.2))
        case .cube: (Vec3(1, 0.48, 0), Vec3(0.9, 0.63, 0))
        case .fox: (Vec3(0.95, 0.5, 0.15), Vec3(0.97, 0.95, 0.9))
        case .robot: (Vec3(0.6, 0.65, 0.72), Vec3(0.3, 0.9, 1))
        case .ghost: (Vec3(0.92, 0.94, 1), Vec3(0.2, 0.2, 0.3))
        case .crown: (Vec3(1, 0.78, 0.2), Vec3(0.85, 0.15, 0.25))
        case .sentinel: (Vec3(0.22, 0.36, 0.6), Vec3(1, 0.48, 0))
        }
    }

    /// 8×8 pixels, row by row from the top.
    var rows: [String] {
        switch self {
        case .recruit: ["..++++..", ".++++++.", ".######.", "#.##.###", "########", ".##..##.", "..####..", "...##..."]
        case .helmet: ["..####..", ".######.", "########", "#++++++#", ".+#++#+.", ".++++++.", "..+..+..", "...++..."]
        case .wolf: ["#......#", "##....##", "########", "#+#++#+#", "########", ".##++##.", "..#++#..", "...##..."]
        case .eagle: ["..####..", ".######.", "##+#####", "###++###", "####++#.", ".###+...", "..###...", "...##..."]
        case .cube: ["...##...", ".######.", "########", "++####++", "+++##+++", "++++++++", ".++++++.", "...++..."]
        case .fox: ["#......#", "##....##", "########", "#+#++#+#", "++####++", ".++##++.", "..++++..", "...##..."]
        case .robot: ["...##...", "...##...", "########", "#++##++#", "########", "#.####.#", "#.#..#.#", "########"]
        case .ghost: [".######.", "########", "#+##+###", "#+##+###", "########", "########", "########", "#.##.##."]
        case .crown: ["#..##..#", "##.##.##", "########", "#+#++#+#", "########", "........", "........", "........"]
        case .sentinel: ["..####..", ".#++++#.", "#+#++#+#", "#++++++#", "#+####+#", ".#++++#.", "..#++#..", "...##..."]
        }
    }
}

/// The banner behind the player's name on the profile and at the end of a match.
enum PlayerCard: String, CaseIterable, Codable, Identifiable, Unlockable {
    case plain, dusk, frost, harbour, jungle, circuit, inferno, royal, broken

    var id: String { rawValue }
    var titleKey: String { "card.\(rawValue)" }
    var unlockLevel: Int { [1, 3, 9, 13, 19, 27, 35, 50, 1][PlayerCard.allCases.firstIndex(of: self) ?? 0] }
    /// Broken Blocks: finish the campaign once.
    var starsNeeded: Int { self == .broken ? CampaignChapter.allCases.count : 0 }

    /// Two colours of a diagonal gradient and the colour of the blocks scattered over it.
    var colors: (Vec3, Vec3, Vec3) {
        switch self {
        case .plain: (Vec3(0.16, 0.16, 0.17), Vec3(0.11, 0.11, 0.12), Vec3(0.24, 0.24, 0.26))
        case .dusk: (Vec3(0.95, 0.5, 0.3), Vec3(0.35, 0.2, 0.45), Vec3(1, 0.75, 0.4))
        case .frost: (Vec3(0.75, 0.88, 0.98), Vec3(0.3, 0.45, 0.65), Vec3(1, 1, 1))
        case .harbour: (Vec3(0.2, 0.45, 0.7), Vec3(0.1, 0.18, 0.3), Vec3(0.8, 0.35, 0.2))
        case .jungle: (Vec3(0.35, 0.6, 0.3), Vec3(0.12, 0.25, 0.12), Vec3(0.6, 0.8, 0.3))
        case .circuit: (Vec3(0.05, 0.12, 0.15), Vec3(0.02, 0.05, 0.08), Vec3(0.2, 0.95, 0.85))
        case .inferno: (Vec3(0.95, 0.35, 0.05), Vec3(0.25, 0.04, 0.04), Vec3(1, 0.8, 0.2))
        case .royal: (Vec3(0.3, 0.2, 0.6), Vec3(0.1, 0.06, 0.25), Vec3(1, 0.8, 0.3))
        case .broken: (Vec3(1, 0.48, 0), Vec3(0.06, 0.06, 0.06), Vec3(0.9, 0.63, 0))
        }
    }
}
