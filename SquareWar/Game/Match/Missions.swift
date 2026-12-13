//
//  Missions.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import simd

/// The ten lessons of the training campaign.
enum MissionID: String, CaseIterable, Identifiable, Hashable {
    case movement, jumping, firstShots, headshots, recoil, grenades, buying, wallbang, ladders, finalExam

    var id: String { rawValue }
    var number: Int { (MissionID.allCases.firstIndex(of: self) ?? 0) + 1 }
    var titleKey: String { "mission.\(rawValue)" }
    var detailKey: String { "mission.\(rawValue).detail" }

    var symbol: String {
        switch self {
        case .movement: "figure.walk"
        case .jumping: "figure.jumprope"
        case .firstShots: "scope"
        case .headshots: "person.crop.circle.badge.xmark"
        case .recoil: "arrow.up.and.down.and.arrow.left.and.right"
        case .grenades: "circle.circle.fill"
        case .buying: "cart.fill"
        case .wallbang: "square.split.1x2.fill"
        case .ladders: "stairs"
        case .finalExam: "graduationcap.fill"
        }
    }

    /// The match a lesson is played in.
    var config: GameConfig {
        switch self {
        case .finalExam:
            GameConfig(mode: .bombDefusal, map: .sandstoneCitadel, team: .attackers, botsPerTeam: 2, difficulty: .easy, length: .short, mission: self)
        default:
            GameConfig(mode: .freeTraining, map: .sandstoneCitadel, mission: self)
        }
    }

    /// How many things the lesson asks for.
    var goal: Int {
        switch self {
        case .movement: 5
        case .jumping: 3
        case .firstShots: 5
        case .headshots: 5
        case .recoil: 3
        case .grenades: 3
        case .buying: 3
        case .wallbang: 1
        case .ladders: 1
        case .finalExam: 1
        }
    }

    /// Seconds for three stars.
    var parTime: Double {
        switch self {
        case .movement: 45
        case .jumping: 40
        case .firstShots: 30
        case .headshots: 60
        case .recoil: 90
        case .grenades: 45
        case .buying: 30
        case .wallbang: 60
        case .ladders: 60
        case .finalExam: 300
        }
    }
}

/// A lesson being played: counts progress from game events and draws guide markers.
struct MissionRun {
    let id: MissionID
    var progress = 0
    var done = false
    var failed = false
    var elapsed: Double = 0
    var markers: [Vec3] = []
    var grenadeKinds: Set<WeaponID> = []
    var boughtKinds: Set<String> = []

    init(id: MissionID) { self.id = id }

    var status: MissionStatus {
        MissionStatus(titleKey: id.titleKey, objective: L10n.format("mission.progress", progress, id.goal),
                      progress: Double(progress) / Double(max(1, id.goal)), done: done, failed: failed)
    }

    var hint: String? {
        guard !done else { return nil }
        return L10n.string("\(id.titleKey).hint")
    }

    mutating func begin(in session: GameSession) {
        progress = 0
        done = false
        elapsed = 0
        switch id {
        case .movement:
            markers = Self.route(in: session.world, from: session.body.position, count: id.goal)
        case .ladders:
            markers = session.world.ladderTops.prefix(1).map { $0 }
        case .buying:
            session.money = 6_000
            session.hud.infiniteMoney = false
        default:
            break
        }
        session.addChat(L10n.string(id.detailKey), sender: nil, team: session.playerTeam)
    }

    mutating func tick(_ dt: Float, in session: GameSession) {
        guard !done else { return }
        elapsed += Double(dt)
        if id == .movement, let next = markers.first, simd_distance(next, session.body.position + Vec3(0, 0.5, 0)) < 1.6 {
            markers.removeFirst()
            step(in: session)
        }
        if id == .ladders, let top = markers.first, simd_distance(top, session.body.position) < 1.8 {
            markers.removeFirst()
            step(in: session)
        }
    }

    mutating func handle(_ event: GameEvent, in session: GameSession) {
        guard !done else { return }
        switch (id, event) {
        case (.jumping, .crouchJumped): step(in: session)
        case (.firstShots, .kill), (.firstShots, .dummyKilled): step(in: session)
        case (.headshots, .kill(_, true, _)), (.headshots, .dummyKilled(true, _)): step(in: session)
        case (.recoil, .recoilBurst(let hits, let shots)) where shots >= 8 && Double(hits) / Double(shots) >= 0.6: step(in: session)
        case (.grenades, .grenadeThrown(let kind)):
            if grenadeKinds.insert(kind).inserted { step(in: session) }
        case (.buying, .bought(let w)):
            let key = w.spec.category == .grenade ? "grenade" : (w.spec.category == .rifle || w.spec.category == .sniper ? "rifle" : "")
            if !key.isEmpty, boughtKinds.insert(key).inserted { step(in: session) }
        case (.buying, .boughtEquipment(let e)) where e == .kevlar || e == .kevlarHelmet:
            if boughtKinds.insert("armor").inserted { step(in: session) }
        case (.wallbang, .kill(_, _, true)), (.wallbang, .dummyKilled(_, true)): step(in: session)
        case (.ladders, .climbed) where markers.isEmpty: step(in: session)
        case (.finalExam, .roundWon): step(in: session)
        case (.finalExam, .matchFinished(let won, _, _, _)) where !won: failed = true
        default: break
        }
    }

    private mutating func step(in session: GameSession) {
        progress = min(id.goal, progress + 1)
        session.audio.play(.moneyEarned, volume: 0.6)
        if progress >= id.goal {
            done = true
            let stars = elapsed <= id.parTime ? 3 : (elapsed <= id.parTime * 2 ? 2 : 1)
            Progression.shared.completeMission(id, stars: stars)
            session.audio.play(.roundWin, volume: 0.7)
            session.addChat(L10n.format("mission.complete", stars), sender: nil, team: session.playerTeam)
        }
    }

    func appendMarkers(to frame: inout FrameData, time: Float) {
        for (i, m) in markers.enumerated() {
            let bob = sin(time * 3 + Float(i)) * 0.15
            let alpha: Float = i == 0 ? 0.55 : 0.18
            frame.translucent.append(.box(center: m + Vec3(0, 1 + bob, 0), size: Vec3(0.5, 0.5, 0.5), color: Vec4(0.3, 1, 0.5, alpha), emissive: true))
            if i == 0 {
                frame.translucent.append(.box(center: m + Vec3(0, 6, 0), size: Vec3(0.12, 10, 0.12), color: Vec4(0.3, 1, 0.5, 0.2), emissive: true))
            }
        }
    }

    /// Walkable points spread around the map, nearest first.
    static func route(in world: World, from start: Vec3, count: Int) -> [Vec3] {
        guard let nav = world.nav else { return [] }
        var points: [Vec3] = []
        var current = start
        var rng = SeededRandom(seed: 42)
        var tries = 0
        while points.count < count && tries < 400 {
            tries += 1
            let angle = rng.unit() * 2 * .pi
            let distance = rng.range(8, 16)
            let candidate = current + Vec3(sin(angle) * distance, 0, cos(angle) * distance)
            guard let node = nav.nearest(to: candidate) else { continue }
            let p = nav.position(node)
            guard simd_distance(p, current) > 6, abs(p.y - current.y) < 4, nav.path(from: current, to: p, maxExpanded: 4_000) != nil else { continue }
            points.append(p)
            current = p
        }
        return points
    }
}
