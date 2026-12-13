//
//  Progression.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import Observation
import simd

/// A colour scheme for weapon models, unlocked with levels.
enum WeaponSkin: String, CaseIterable, Codable, Identifiable {
    case factory, desert, arctic, forest, crimson, cobalt, neon, gold

    var id: String { rawValue }
    var titleKey: String { "skin.\(rawValue)" }
    var unlockLevel: Int {
        switch self {
        case .factory: 1
        case .desert: 4
        case .arctic: 8
        case .forest: 12
        case .crimson: 18
        case .cobalt: 24
        case .neon: 32
        case .gold: 45
        }
    }

    /// The colours the pattern is made of (empty for the factory finish).
    var palette: [Vec3] {
        switch self {
        case .factory: []
        case .desert: [Vec3(0.78, 0.66, 0.45), Vec3(0.6, 0.47, 0.3), Vec3(0.88, 0.8, 0.62)]
        case .arctic: [Vec3(0.86, 0.94, 1), Vec3(0.62, 0.8, 0.95), Vec3(0.97, 0.99, 1)]
        case .forest: [Vec3(0.3, 0.42, 0.22), Vec3(0.2, 0.27, 0.15), Vec3(0.46, 0.5, 0.3)]
        case .crimson: [Vec3(0.13, 0.1, 0.1), Vec3(0.18, 0.12, 0.1), Vec3(1, 0.42, 0.08)]
        case .cobalt: [Vec3(0.2, 0.36, 0.78), Vec3(0.14, 0.24, 0.55)]
        case .neon: [Vec3(0.15, 0.95, 0.85), Vec3(0.95, 0.2, 0.75)]
        case .gold: [Vec3(0.95, 0.74, 0.25), Vec3(1, 0.88, 0.5)]
        }
    }

    /// The colour of one block of a gun painted with this finish. Each block takes a colour of the pattern,
    /// shaded by how light the original part was, so the gun keeps its shape.
    func color(base: Vec3, block: Int) -> Vec3 {
        let p = palette
        guard !p.isEmpty else { return base }
        let shade = 0.55 + 0.6 * simd_dot(base, Vec3(0.3, 0.59, 0.11)) / 0.35
        let pick: Int
        switch self {
        case .crimson:
            // Lava: dark rock with glowing cracks on about one block in four.
            pick = Hash.unit(block, 11, seed: 31) < 0.27 ? 2 : (block % 2)
            return pick == 2 ? p[2] : p[pick] * min(1.4, shade)
        case .neon, .gold, .cobalt:
            pick = block % p.count
        default:
            pick = min(p.count - 1, Int(Hash.unit(block, 7, seed: 19) * Float(p.count)))
        }
        return simd_min(Vec3(repeating: 1), p[pick] * min(1.3, shade))
    }
}

/// Uniform colours for the player's own team. Attackers stay warm and defenders cool in every style,
/// so the two teams are always told apart.
enum TeamStyle: String, CaseIterable, Codable, Identifiable {
    case standard, urban, woodland, sand, night, royal

    var id: String { rawValue }
    var titleKey: String { "style.\(rawValue)" }
    var unlockLevel: Int { [1, 5, 10, 16, 26, 36][TeamStyle.allCases.firstIndex(of: self) ?? 0] }

    /// Uniform, accent and trousers for a team, or nil for the standard look.
    func colors(for team: Team) -> (uniform: Vec3, accent: Vec3, trousers: Vec3)? {
        let t = team == .terrorist
        switch self {
        case .standard: return nil
        case .urban: return t ? (Vec3(0.5, 0.3, 0.26), Vec3(0.62, 0.62, 0.6), Vec3(0.3, 0.3, 0.32)) : (Vec3(0.3, 0.38, 0.5), Vec3(0.7, 0.72, 0.74), Vec3(0.32, 0.33, 0.36))
        case .woodland: return t ? (Vec3(0.55, 0.35, 0.16), Vec3(0.32, 0.4, 0.2), Vec3(0.26, 0.3, 0.18)) : (Vec3(0.2, 0.38, 0.45), Vec3(0.3, 0.42, 0.24), Vec3(0.22, 0.28, 0.18))
        case .sand: return t ? (Vec3(0.7, 0.36, 0.2), Vec3(0.86, 0.74, 0.52), Vec3(0.62, 0.52, 0.36)) : (Vec3(0.3, 0.46, 0.62), Vec3(0.86, 0.76, 0.56), Vec3(0.6, 0.52, 0.38))
        case .night: return t ? (Vec3(0.36, 0.12, 0.12), Vec3(0.85, 0.2, 0.15), Vec3(0.12, 0.11, 0.12)) : (Vec3(0.12, 0.18, 0.36), Vec3(0.3, 0.7, 1), Vec3(0.1, 0.11, 0.14))
        case .royal: return t ? (Vec3(0.6, 0.14, 0.22), Vec3(0.95, 0.75, 0.3), Vec3(0.28, 0.1, 0.14)) : (Vec3(0.2, 0.22, 0.6), Vec3(0.95, 0.78, 0.3), Vec3(0.14, 0.14, 0.32))
        }
    }
}

/// A small pixel picture players put on walls with the spray key.
enum SprayPattern: String, CaseIterable, Codable, Identifiable {
    case square, star, skull, heart, arrow, crown, lightning, smile

    var id: String { rawValue }
    var titleKey: String { "spray.\(rawValue)" }
    var unlockLevel: Int { [1, 3, 6, 10, 15, 21, 28, 38][SprayPattern.allCases.firstIndex(of: self) ?? 0] }

    var color: Vec3 {
        switch self {
        case .square: Vec3(0.95, 0.7, 0.2)
        case .star: Vec3(1, 0.85, 0.2)
        case .skull: Vec3(0.92, 0.92, 0.9)
        case .heart: Vec3(0.95, 0.25, 0.3)
        case .arrow: Vec3(0.3, 0.75, 1)
        case .crown: Vec3(1, 0.75, 0.15)
        case .lightning: Vec3(0.55, 0.9, 1)
        case .smile: Vec3(0.4, 0.95, 0.45)
        }
    }

    /// 8×8 pixels, row by row from the top, "#" filled.
    var rows: [String] {
        switch self {
        case .square: ["########", "#......#", "#.####.#", "#.#..#.#", "#.#..#.#", "#.####.#", "#......#", "########"]
        case .star: ["...##...", "...##...", "########", ".######.", "..####..", ".##..##.", "##....##", "........"]
        case .skull: [".######.", "########", "##.##.##", "##.##.##", "########", ".######.", ".#.##.#.", "........"]
        case .heart: [".##..##.", "########", "########", "########", ".######.", "..####..", "...##...", "........"]
        case .arrow: ["...##...", "..####..", ".######.", "########", "...##...", "...##...", "...##...", "...##..."]
        case .crown: ["#..##..#", "##.##.##", "########", "########", "#.#..#.#", "########", "########", "........"]
        case .lightning: ["....###.", "...###..", "..###...", ".######.", "...###..", "..###...", ".##.....", "#......."]
        case .smile: [".######.", "#......#", "#.#..#.#", "#......#", "#.#..#.#", "#..##..#", "#......#", ".######."]
        }
    }
}

/// A spray painted on a wall.
struct Spray {
    var pattern: SprayPattern
    var position: Vec3
    var normal: Vec3
    var owner: Int

    func instances() -> [CubeInstance] {
        var out: [CubeInstance] = []
        let n = simd_normalize(normal)
        let up: Vec3 = abs(n.y) > 0.9 ? Vec3(0, 0, -1) : Vec3(0, 1, 0)
        let right = simd_normalize(simd_cross(up, n))
        let realUp = simd_cross(n, right)
        let pixel: Float = 0.11
        let base = position + n * 0.012
        let color = Vec4(ColorSpace.linear(pattern.color), 0.85)
        for (y, row) in pattern.rows.enumerated() {
            for (x, ch) in row.enumerated() where ch == "#" {
                let c = base + right * ((Float(x) - 3.5) * pixel) + realUp * ((3.5 - Float(y)) * pixel)
                let size = right * pixel + realUp * pixel + n * 0.004
                out.append(.box(center: c, size: simd_abs(size) + Vec3(repeating: 0.001), color: color, light: 1))
            }
        }
        return out
    }
}

/// A local achievement.
enum Achievement: String, CaseIterable, Codable, Identifiable {
    case firstBlood, sharpshooter, wallbanger, demolition, defuser, rescuer, clutch, ecoWarrior, flashMaster,
         marathon, champion, expertSlayer, armsRaceWinner, aimAce, graduate, collector

    var id: String { rawValue }
    var titleKey: String { "achievement.\(rawValue)" }
    var detailKey: String { "achievement.\(rawValue).detail" }
    var symbol: String {
        switch self {
        case .firstBlood: "drop.fill"
        case .sharpshooter: "scope"
        case .wallbanger: "square.split.1x2"
        case .demolition: "burst.fill"
        case .defuser: "scissors"
        case .rescuer: "person.2.fill"
        case .clutch: "bolt.shield.fill"
        case .ecoWarrior: "dollarsign.circle"
        case .flashMaster: "sun.max.fill"
        case .marathon: "figure.run"
        case .champion: "trophy.fill"
        case .expertSlayer: "star.circle.fill"
        case .armsRaceWinner: "arrow.triangle.2.circlepath"
        case .aimAce: "target"
        case .graduate: "graduationcap.fill"
        case .collector: "paintpalette.fill"
        }
    }
}

/// A daily or weekly goal counted from game events.
struct Challenge: Codable, Equatable, Identifiable {
    enum Kind: String, Codable, CaseIterable {
        case kills, headshots, wins, plants, defuses, rescues, grenadeHits, flashes, rounds, wallbangs, knifeKills, pistolKills
        case deagleKills, flawlessRounds
    }

    var kind: Kind
    var target: Int
    var progress = 0
    var weekly: Bool
    var xp: Int

    var id: String { "\(weekly ? "w" : "d")-\(kind.rawValue)" }
    var done: Bool { progress >= target }
    var titleKey: String { "challenge.\(kind.rawValue)" }
}

/// Everything earned over time: XP, levels, unlocks, achievements, challenges and map stars.
struct ProgressData: Codable, Equatable {
    var xp = 0
    var achievements: [String: Date] = [:]
    var counters: [String: Int] = [:]
    var daily: [Challenge] = []
    var dailyDay = ""
    var weekly: [Challenge] = []
    var weeklyWeek = ""
    var mapStars: [String: Int] = [:]
    var missionsDone: [String: Int] = [:]
    var campaignStars: [String: Int] = [:]
    var skin: WeaponSkin = .factory
    var spray: SprayPattern = .square
    var style: TeamStyle = .standard
    var knife: KnifeFinish = .factory
    var avatar: PlayerAvatar = .recruit
    var card: PlayerCard = .plain

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func v<T: Decodable>(_ key: CodingKeys, _ fallback: T) -> T { (try? c.decodeIfPresent(T.self, forKey: key)) ?? fallback }
        xp = v(.xp, 0); achievements = v(.achievements, [:]); counters = v(.counters, [:])
        daily = v(.daily, []); dailyDay = v(.dailyDay, ""); weekly = v(.weekly, []); weeklyWeek = v(.weeklyWeek, "")
        mapStars = v(.mapStars, [:]); missionsDone = v(.missionsDone, [:]); skin = v(.skin, .factory); spray = v(.spray, .square)
        style = v(.style, .standard)
        campaignStars = v(.campaignStars, [:])
        knife = v(.knife, .factory); avatar = v(.avatar, .recruit); card = v(.card, .plain)
    }
}

@Observable
final class Progression {
    static let shared = Progression()
    static let maxLevel = 100

    private(set) var data: ProgressData
    /// The newest unlocked achievement, shown as a toast.
    var toast: Achievement?

    static let fileName = "progress"

    private init() {
        data = SaveFile.load(ProgressData.self, name: Self.fileName) ?? ProgressData()
        refreshChallenges()
    }

    func save() {
        SaveFile.save(data, name: Self.fileName)
        CloudSync.shared.push()
    }

    /// Takes the progress made on another device.
    func adopt(_ remote: ProgressData) {
        data = remote
        refreshChallenges()
        SaveFile.save(data, name: Self.fileName)
    }

    func reset() {
        data = ProgressData()
        refreshChallenges()
        save()
    }

    /// Forgets all progress, backups included.
    func erase() {
        data = ProgressData()
        refreshChallenges()
        SaveFile.delete(name: Self.fileName)
        CloudSync.shared.erase()
    }

    // MARK: Levels

    /// XP needed to go from `level` to the next one.
    static func xpForLevel(_ level: Int) -> Int { 400 + (level - 1) * 120 }

    static func level(forXP xp: Int) -> (level: Int, into: Int, needed: Int) {
        var level = 1
        var left = xp
        while level < maxLevel && left >= xpForLevel(level) {
            left -= xpForLevel(level)
            level += 1
        }
        return (level, left, level < maxLevel ? xpForLevel(level) : 0)
    }

    var level: Int { Self.level(forXP: data.xp).level }
    var levelProgress: Double {
        let l = Self.level(forXP: data.xp)
        return l.needed > 0 ? Double(l.into) / Double(l.needed) : 1
    }

    func addXP(_ amount: Int) {
        guard amount > 0 else { return }
        data.xp += amount
        if WeaponSkin.allCases.allSatisfy({ $0.unlockLevel <= level }) { unlock(.collector) }
        save()
        GameCenter.shared.submit(data.xp, to: .experience)
    }

    // MARK: Cosmetics

    var selectedSkin: WeaponSkin { data.skin.unlockLevel <= level ? data.skin : .factory }
    var selectedSpray: SprayPattern? { data.spray.unlockLevel <= level ? data.spray : .square }

    var selectedStyle: TeamStyle { data.style.unlockLevel <= level ? data.style : .standard }

    func select(style: TeamStyle) {
        guard style.unlockLevel <= level else { return }
        data.style = style
        save()
    }

    func select(skin: WeaponSkin) {
        guard skin.unlockLevel <= level else { return }
        data.skin = skin
        save()
    }

    func select(spray: SprayPattern) {
        guard spray.unlockLevel <= level else { return }
        data.spray = spray
        save()
    }

    static func crosshairUnlockLevel(_ c: CrosshairColor) -> Int {
        let index = CrosshairColor.allCases.firstIndex(of: c) ?? 0
        return index < 3 ? 1 : 2 + index * 3
    }

    // MARK: Achievements

    func unlock(_ a: Achievement) {
        guard data.achievements[a.rawValue] == nil else { return }
        data.achievements[a.rawValue] = Date()
        toast = a
        data.xp += 100
        save()
        GameCenter.shared.report(a)
        GameCenter.shared.submit(data.xp, to: .experience)
    }

    func isUnlocked(_ a: Achievement) -> Bool { data.achievements[a.rawValue] != nil }

    private func count(_ key: String, by n: Int = 1) -> Int {
        data.counters[key, default: 0] += n
        return data.counters[key] ?? 0
    }

    // MARK: Map stars

    func stars(for map: MapID) -> Int { data.mapStars[map.rawValue] ?? 0 }

    func recordWin(on map: MapID, difficulty: BotDifficulty) {
        let stars: Int
        switch difficulty {
        case .beginner, .easy: stars = 1
        case .normal: stars = 1
        case .hard: stars = 2
        case .expert: stars = 3
        }
        if stars > self.stars(for: map) { data.mapStars[map.rawValue] = stars }
    }

    // MARK: Missions

    func missionStars(_ id: MissionID) -> Int { data.missionsDone[id.rawValue] ?? 0 }

    func completeMission(_ id: MissionID, stars: Int) {
        let first = data.missionsDone[id.rawValue] == nil
        data.missionsDone[id.rawValue] = max(stars, data.missionsDone[id.rawValue] ?? 0)
        if first { data.xp += 150 }
        if MissionID.allCases.allSatisfy({ data.missionsDone[$0.rawValue] != nil }) { unlock(.graduate) }
        save()
    }

    // MARK: Campaign

    func chapterStars(_ chapter: CampaignChapter) -> Int { data.campaignStars[chapter.rawValue] ?? 0 }

    /// A chapter opens once the one before it has a star.
    func chapterUnlocked(_ chapter: CampaignChapter) -> Bool {
        guard let previous = chapter.previous else { return true }
        return chapterStars(previous) > 0
    }

    func completeChapter(_ chapter: CampaignChapter, stars: Int) {
        let first = data.campaignStars[chapter.rawValue] == nil
        data.campaignStars[chapter.rawValue] = max(stars, data.campaignStars[chapter.rawValue] ?? 0)
        if first { data.xp += 300 }
        save()
    }

    // MARK: Challenges

    static func dayKey(_ date: Date = Date()) -> String {
        let c = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        return "\(c.year ?? 0)-\(c.month ?? 0)-\(c.day ?? 0)"
    }

    static func weekKey(_ date: Date = Date()) -> String {
        let c = Calendar(identifier: .iso8601).dateComponents([.yearForWeekOfYear, .weekOfYear], from: date)
        return "\(c.yearForWeekOfYear ?? 0)-W\(c.weekOfYear ?? 0)"
    }

    /// New daily and weekly challenges, picked from the date so everyone gets the same ones that day.
    func refreshChallenges(now: Date = Date()) {
        let day = Self.dayKey(now)
        if data.dailyDay != day {
            data.dailyDay = day
            data.daily = Self.makeChallenges(seed: day, count: 3, weekly: false)
        }
        let week = Self.weekKey(now)
        if data.weeklyWeek != week {
            data.weeklyWeek = week
            data.weekly = Self.makeChallenges(seed: week, count: 3, weekly: true)
        }
    }

    static func makeChallenges(seed: String, count: Int, weekly: Bool) -> [Challenge] {
        var hash: UInt64 = 1469598103934665603
        for b in seed.utf8 { hash = (hash ^ UInt64(b)) &* 1099511628211 }
        var rng = SeededRandom(seed: hash)
        var kinds = Challenge.Kind.allCases.shuffledDeterministic(&rng)
        var out: [Challenge] = []
        for _ in 0..<count {
            let kind = kinds.removeFirst()
            let base: Int
            switch kind {
            case .kills: base = 25
            case .headshots: base = 10
            case .wins: base = 2
            case .plants, .defuses, .rescues: base = 2
            case .grenadeHits, .flashes: base = 5
            case .rounds: base = 10
            case .wallbangs, .knifeKills: base = 2
            case .pistolKills: base = 8
            case .deagleKills: base = 5
            case .flawlessRounds: base = 3
            }
            let target = weekly ? base * 5 : base
            out.append(Challenge(kind: kind, target: target, weekly: weekly, xp: weekly ? 1_200 : 300))
        }
        return out
    }

    private func advance(_ kind: Challenge.Kind, by n: Int = 1) {
        // Only here, not on every event: shots arrive many times a second.
        refreshChallenges()
        for i in data.daily.indices where data.daily[i].kind == kind && !data.daily[i].done {
            data.daily[i].progress += n
            if data.daily[i].done { data.xp += data.daily[i].xp }
        }
        for i in data.weekly.indices where data.weekly[i].kind == kind && !data.weekly[i].done {
            data.weekly[i].progress += n
            if data.weekly[i].done { data.xp += data.weekly[i].xp }
        }
    }

    // MARK: Events

    func handle(_ event: GameEvent) {
        switch event {
        case .kill(let weapon, let headshot, let wallbang):
            advance(.kills)
            if headshot { advance(.headshots) }
            if wallbang { advance(.wallbangs); unlock(.wallbanger) }
            if weapon == .knife { advance(.knifeKills) }
            if weapon.spec.category == .pistol { advance(.pistolKills) }
            if weapon == .deagle { advance(.deagleKills) }
            unlock(.firstBlood)
            if headshot && count("headshots") >= 100 { unlock(.sharpshooter) }
        case .roundWon(let pistolsOnly, let clutch):
            advance(.rounds)
            if clutch >= 3 { unlock(.clutch) }
            if pistolsOnly && count("ecoWins") >= 5 { unlock(.ecoWarrior) }
        case .roundLost:
            break
        case .flawlessRound:
            advance(.flawlessRounds)
        case .matchFinished(let won, let mode, let map, let difficulty):
            if won {
                advance(.wins)
                recordWin(on: map, difficulty: difficulty)
                if count("wins") >= 10 { unlock(.champion) }
                if difficulty == .expert { unlock(.expertSlayer) }
                if mode == .armsRace { unlock(.armsRaceWinner) }
            }
            if count("matches") >= 50 { unlock(.marathon) }
            save()
        case .bombPlanted:
            advance(.plants)
            if count("plants") >= 10 { unlock(.demolition) }
        case .bombDefused:
            advance(.defuses)
            if count("defuses") >= 5 { unlock(.defuser) }
        case .hostageRescued:
            advance(.rescues)
            if count("rescues") >= 10 { unlock(.rescuer) }
        case .enemyFlashed:
            advance(.flashes)
            if count("flashes") >= 25 { unlock(.flashMaster) }
        case .grenadeHit:
            advance(.grenadeHits)
        default:
            break
        }
    }
}

// MARK: - Knives, avatars and cards

extension Progression {
    /// Every campaign star earned so far.
    var campaignStarTotal: Int { data.campaignStars.values.reduce(0, +) }

    func isOpen(_ item: some Unlockable) -> Bool { item.isOpen(level: level, stars: campaignStarTotal) }

    var selectedKnife: KnifeFinish { isOpen(data.knife) ? data.knife : .factory }
    var selectedAvatar: PlayerAvatar { isOpen(data.avatar) ? data.avatar : .recruit }
    var selectedCard: PlayerCard { isOpen(data.card) ? data.card : .plain }

    func select(knife: KnifeFinish) {
        guard isOpen(knife) else { return }
        data.knife = knife
        save()
    }

    func select(avatar: PlayerAvatar) {
        guard isOpen(avatar) else { return }
        data.avatar = avatar
        save()
    }

    func select(card: PlayerCard) {
        guard isOpen(card) else { return }
        data.card = card
        save()
    }
}
