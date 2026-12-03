//
//  ArsenalView.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI
import simd

/// Every weapon of the game: a turning 3D view in the chosen finish, its numbers and its recoil pattern.
struct ArsenalView: View {
    @State private var category: WeaponCategory = .rifle
    @State private var selected: WeaponID = .ak47

    private static let categories: [WeaponCategory] = [.pistol, .shotgun, .smg, .rifle, .sniper, .machineGun, .knife, .grenade]

    private var weapons: [WeaponID] { WeaponID.allCases.filter { $0.spec.category == category } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        ForEach(Self.categories, id: \.self) { c in
                            Button {
                                AudioEngine.shared.play(.uiClick)
                                category = c
                                if let first = WeaponID.allCases.first(where: { $0.spec.category == c }) { selected = first }
                            } label: {
                                Text(LocalizedStringKey(c.titleKey))
                            }
                            .buttonStyle(VoxelButtonStyle(kind: c == category ? .primary : .secondary, compact: true))
                        }
                    }
                }
                .scrollIndicators(.hidden)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 96), spacing: 8)], spacing: 8) {
                    ForEach(weapons, id: \.self) { id in
                        Button {
                            AudioEngine.shared.play(.uiClick)
                            selected = id
                        } label: {
                            VStack(spacing: 4) {
                                WeaponIconView(id: id).frame(height: 30)
                                Text(verbatim: id.spec.displayName).font(.caption.weight(.semibold)).lineLimit(1)
                            }
                            .padding(8)
                            .frame(maxWidth: .infinity)
                            .background(id == selected ? Palette.amber.opacity(0.22) : Color.primary.opacity(0.05), in: PixelCornerShape(step: 3))
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(id == selected ? .isSelected : [])
                    }
                }

                WeaponDetail(id: selected)
            }
        }
        .scrollIndicators(.hidden)
    }
}

/// The selected weapon: turning model, numbers and spray pattern.
private struct WeaponDetail: View {
    let id: WeaponID

    private var spec: WeaponSpec { id.spec }
    private var isGun: Bool { ![.knife, .grenade, .objective].contains(spec.category) }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(verbatim: spec.displayName).font(.system(.title2, design: .rounded, weight: .heavy))
                Spacer()
                Text(verbatim: spec.price > 0 ? "$\(spec.price)" : L10n.string("arsenal.free"))
                    .font(.headline.monospacedDigit())
                    .foregroundStyle(Palette.gold)
            }
            HStack(spacing: 8) {
                Label(LocalizedStringKey(teamKey), systemImage: "person.2.fill")
                if !spec.zoom.isEmpty { Label("arsenal.scope", systemImage: "scope") }
                if spec.silencerToggle { Label("arsenal.silencer", systemImage: "speaker.slash.fill") }
            }
            .font(.caption.weight(.semibold))
            .foregroundStyle(.secondary)

            WeaponTurntable(id: id)
                .frame(height: 170)
                .background(Color.black.opacity(0.25), in: PixelCornerShape(step: 4))

            if spec.category != .grenade {
                VStack(spacing: 6) {
                    BreakdownRow(title: Text("arsenal.damage"), value: damageText, fraction: Double(spec.damage * Float(spec.pellets)) / ArsenalScale.damage)
                    if isGun {
                        BreakdownRow(title: Text("arsenal.fireRate"), value: String(format: L10n.string("arsenal.rpm"), rpm), fraction: Double(rpm) / ArsenalScale.rpm)
                        BreakdownRow(title: Text("arsenal.accuracy"), value: "", fraction: 1 - Double(spec.spreadBase + spec.spreadFire) / ArsenalScale.spread)
                        BreakdownRow(title: Text("arsenal.recoil"), value: "", fraction: Double(spec.recoilVertical) / ArsenalScale.recoil)
                        BreakdownRow(title: Text("arsenal.armorPen"), value: "\(Int(spec.armorPenetration * 100))%", fraction: Double(spec.armorPenetration))
                    }
                    BreakdownRow(title: Text("arsenal.mobility"), value: String(format: "%.1f", spec.speed), fraction: Double(spec.speed) / ArsenalScale.speed)
                }
            }

            if isGun {
                HStack(spacing: 10) {
                    StatTile(title: "arsenal.magazine", value: "\(spec.magazine)/\(spec.reserve)", symbol: "rectangle.stack.fill")
                    StatTile(title: "arsenal.reload", value: String(format: "%.1f s", spec.reloadTime), symbol: "arrow.triangle.2.circlepath")
                    StatTile(title: "arsenal.reward", value: "$\(MatchRules.killReward(id))", symbol: "dollarsign.circle.fill")
                }
                if spec.magazine > 1 {
                    SectionHeader(key: "arsenal.pattern")
                    RecoilPatternView(spec: spec)
                        .frame(height: 150)
                        .background(Color.black.opacity(0.25), in: PixelCornerShape(step: 4))
                    Text("arsenal.patternHint").font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .animation(.snappy, value: id)
    }

    private var rpm: Int { Int((60 / max(0.01, spec.fireInterval)).rounded()) }

    private var damageText: String {
        spec.pellets > 1 ? "\(Int(spec.damage))×\(spec.pellets)" : "\(Int(spec.damage))"
    }

    private var teamKey: String {
        switch spec.team {
        case .both: "arsenal.bothTeams"
        case .terrorist: Team.terrorist.titleKey
        case .counterTerrorist: Team.counterTerrorist.titleKey
        }
    }
}

/// Largest values among the guns, so the bars compare weapons with each other.
private enum ArsenalScale {
    private static var guns: [WeaponSpec] { WeaponID.allCases.map(\.spec).filter { ![.knife, .grenade, .objective].contains($0.category) } }
    static let damage = Double(guns.map { $0.damage * Float($0.pellets) }.max() ?? 1)
    static let rpm = Double(guns.map { 60 / max(0.01, $0.fireInterval) }.max() ?? 1)
    static let spread = Double(guns.map { $0.spreadBase + $0.spreadFire }.max() ?? 1) * 1.05
    static let recoil = Double(guns.map(\.recoilVertical).max() ?? 1)
    static let speed = Double(WeaponID.allCases.map(\.spec.speed).max() ?? 1)
}

/// A small 3D view of the weapon's boxes, drawn back to front and turning slowly. Dragging turns it by hand.
struct WeaponTurntable: View {
    let id: WeaponID
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dragAngle: Float = 0
    @State private var baseAngle: Float = 0

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let spin = reduceMotion ? 0 : Float(timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 3600)) * 0.5
            Canvas { context, size in
                draw(context: context, size: size, angle: .pi / 2 + 0.5 + baseAngle + dragAngle + spin)
            }
        }
        .gesture(
            DragGesture()
                .onChanged { dragAngle = Float($0.translation.width) * 0.012 }
                .onEnded { _ in baseAngle += dragAngle; dragAngle = 0 }
        )
        .accessibilityHidden(true)
    }

    private struct Face {
        var points: [CGPoint]
        var depth: Float
        var color: Color
    }

    private func draw(context: GraphicsContext, size: CGSize, angle: Float) {
        let spec = id.spec
        var boxes = WeaponModel.boxes(for: id)
        if spec.model.dual { boxes += boxes.map { var b = $0; b.center.x -= 0.3; return b } }
        guard !boxes.isEmpty else { return }
        let skin: WeaponSkin = [.knife, .grenade, .objective].contains(spec.category) ? .factory : Progression.shared.selectedSkin

        // Centre the model, then turn it and tilt it a little towards the viewer.
        var lo = Vec3(repeating: .greatestFiniteMagnitude), hi = Vec3(repeating: -.greatestFiniteMagnitude)
        for b in boxes { lo = simd_min(lo, b.center - b.size / 2); hi = simd_max(hi, b.center + b.size / 2) }
        let center = (lo + hi) / 2
        let extent = max(0.05, simd_length(hi - lo))
        let view = Mat4.rotationX(0.32) * .rotationY(angle) * .translation(-center)
        let scale = Float(min(size.width, size.height * 1.8)) * 0.85 / extent
        let light = simd_normalize(Vec3(0.4, 0.8, 0.6))

        let corners: [Vec3] = [Vec3(-0.5, -0.5, -0.5), Vec3(0.5, -0.5, -0.5), Vec3(0.5, 0.5, -0.5), Vec3(-0.5, 0.5, -0.5),
                               Vec3(-0.5, -0.5, 0.5), Vec3(0.5, -0.5, 0.5), Vec3(0.5, 0.5, 0.5), Vec3(-0.5, 0.5, 0.5)]
        let quads: [[Int]] = [[0, 3, 2, 1], [4, 5, 6, 7], [0, 4, 7, 3], [1, 2, 6, 5], [3, 7, 6, 2], [0, 1, 5, 4]]
        var faces: [Face] = []
        for (index, b) in boxes.enumerated() where b.part != .arm && b.part != .hand && b.part != .glove {
            let m = view * b.transform
            let p = corners.map { c -> Vec3 in let v = m * SIMD4<Float>(c, 1); return Vec3(v.x, v.y, v.z) }
            var base = b.color
            if spec.category == .knife { base = Progression.shared.selectedKnife.color(base: base, part: b.part, block: index) }
            else if b.part != .magazine { base = skin.color(base: base, block: index) }
            for q in quads {
                let n = simd_normalize(simd_cross(p[q[1]] - p[q[0]], p[q[2]] - p[q[0]]))
                guard n.z > 0.001 else { continue }
                let shade = 0.45 + 0.75 * max(0, simd_dot(n, light))
                let c = simd_min(Vec3(repeating: 1), base * shade * 1.35 + 0.04)
                let pts = q.map { CGPoint(x: size.width / 2 + CGFloat(p[$0].x * scale), y: size.height / 2 - CGFloat(p[$0].y * scale)) }
                let depth = q.map { p[$0].z }.reduce(0, +) / 4
                faces.append(Face(points: pts, depth: depth, color: Color(red: Double(c.x), green: Double(c.y), blue: Double(c.z))))
            }
        }
        for f in faces.sorted(by: { $0.depth < $1.depth }) {
            var path = Path()
            path.addLines(f.points)
            path.closeSubpath()
            context.fill(path, with: .color(f.color))
            context.stroke(path, with: .color(.black.opacity(0.25)), lineWidth: 0.5)
        }
    }
}

/// Where a full spray of the magazine lands without compensating: one square per bullet,
/// first shot at the bottom, from white to red.
struct RecoilPatternView: View {
    let spec: WeaponSpec

    var body: some View {
        Canvas { context, size in
            let shots = min(spec.magazine, 30)
            let points = (0..<shots).map { spec.recoil(after: Float($0)) }
            let maxX = max(0.01, points.map { abs($0.x) }.max() ?? 0.01)
            let maxY = max(0.01, points.map { abs($0.y) }.max() ?? 0.01)
            let scale = min(Float(size.width) * 0.42 / maxX, Float(size.height) * 0.8 / maxY)
            let dot: CGFloat = 6
            for (i, p) in points.enumerated() {
                let x = size.width / 2 + CGFloat(p.x * scale)
                let y = size.height * 0.9 - CGFloat(abs(p.y) * scale)
                let t = Double(i) / Double(max(1, shots - 1))
                let rect = CGRect(x: x - dot / 2, y: y - dot / 2, width: dot, height: dot)
                context.fill(Path(rect), with: .color(Color(red: 1, green: 1 - t * 0.75, blue: 1 - t * 0.85)))
            }
        }
        .accessibilityHidden(true)
    }
}
