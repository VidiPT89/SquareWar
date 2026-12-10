//
//  SplashView.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI

/// Opening presentation: the logo's blocks fall into place, then the menu takes over after ~3 seconds.
struct SplashView: View {
    let onFinish: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @State private var start = Date()
    @State private var finished = false
    @State private var playedBlocks = 0
    @FocusState private var focused: Bool

    private let duration: Double = 3.1

    var body: some View {
        GeometryReader { proxy in
            // Fit the icon, the logo, the tagline and the credits on short screens too (iPhone in landscape).
            let compact = proxy.size.height < 520
            let spacing: CGFloat = compact ? 12 : 26
            let iconSize = min(132, max(52, proxy.size.height * 0.15))
            let logoRatio = (VoxelLogoLayout(width: 1000).size.height + VoxelLogoLayout(width: 1000).blockSize * 0.4) / 1000
            let room = proxy.size.height - iconSize - spacing * 2 - 30 - (compact ? 70 : 110)
            let logoWidth = max(160, min(proxy.size.width * 0.72, 640, room / logoRatio))
            let layout = VoxelLogoLayout(width: logoWidth)
            ZStack {
                background
                TimelineView(.animation) { timeline in
                    let t = timeline.date.timeIntervalSince(start)
                    VStack(spacing: spacing) {
                        icon(size: iconSize, t: t)
                        logo(layout: layout, t: t)
                        Text("splash.tagline")
                            .font(.system(size: max(15, logoWidth * 0.035), weight: .heavy, design: .rounded))
                            .tracking(4)
                            .textCase(.uppercase)
                            .foregroundStyle(Palette.amber)
                            .opacity(appear(t, at: 1.45))
                            .offset(y: (1 - appear(t, at: 1.45)) * 12)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.bottom, compact ? 50 : 70)
                    .onChange(of: Int(t * 20)) { tick(t, layout: layout) }
                }
                VStack {
                    Spacer()
                    CreditsView(compact: compact)
                        .padding(.bottom, compact ? 12 : 28)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { finish() }
        }
        .focusable()
        .focusEffectDisabled()
        .focused($focused)
        .onKeyPress { _ in
            finish()
            return .handled
        }
        .onAppear {
            start = Date()
            focused = true
            DispatchQueue.main.asyncAfter(deadline: .now() + duration) { finish() }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint(Text("splash.skip"))
    }

    private var background: some View {
        ZStack {
            (scheme == .dark ? Palette.ink : Palette.paper)
            RadialGradient(colors: [Palette.amber.opacity(scheme == .dark ? 0.18 : 0.22), .clear], center: .center, startRadius: 0, endRadius: 520)
            GridPattern()
                .stroke(scheme == .dark ? Color.white.opacity(0.035) : Palette.ink.opacity(0.05), lineWidth: 1)
        }
        .ignoresSafeArea()
    }

    private func appear(_ t: Double, at moment: Double) -> Double {
        if reduceMotion { return min(1, max(0, t / 0.6)) }
        return min(1, max(0, (t - moment) / 0.45))
    }

    /// The app icon drops in first and settles with a small bounce, then glows softly.
    private func icon(size: CGFloat, t: Double) -> some View {
        let p = reduceMotion ? min(1, t / 0.6) : min(1, max(0, t / 0.55))
        let scale = reduceMotion ? 1 : (p < 1 ? 0.4 + 0.6 * bounce(p) : 1 + 0.02 * sin((t - 0.55) * 3))
        return AppIconBadge(size: size, glow: true)
            .scaleEffect(scale)
            .rotationEffect(.degrees(reduceMotion ? 0 : (1 - p) * -12))
            .opacity(min(1, p * 1.6))
    }

    @ViewBuilder
    private func logo(layout: VoxelLogoLayout, t: Double) -> some View {
        Canvas { context, _ in
            let lift = layout.blockSize * 0.4
            if reduceMotion {
                context.opacity = min(1, t / 0.8)
                for block in VoxelLogoLayout.drawOrder(layout.blocks) {
                    let c = VoxelLogoLayout.colors(line: block.line, scheme: scheme)
                    VoxelLogoLayout.drawCube(&context, rect: block.rect.offsetBy(dx: 0, dy: lift), base: c.base, top: c.top, side: c.side, outline: c.outline)
                }
                return
            }
            for block in VoxelLogoLayout.drawOrder(layout.blocks) {
                let local = t - block.delay
                guard local > 0 else { continue }
                let fall = 0.42
                let p = min(1, local / fall)
                let eased = bounce(p)
                let dropHeight = layout.size.height * 1.3 + block.rect.minY
                let y = -dropHeight * (1 - eased)
                let c = VoxelLogoLayout.colors(line: block.line, scheme: scheme)
                let rect = block.rect.offsetBy(dx: 0, dy: y + lift)
                VoxelLogoLayout.drawCube(&context, rect: rect, base: c.base, top: c.top, side: c.side, outline: c.outline)
                // Small square debris when the block lands.
                let since = local - fall * 0.72
                if since > 0 && since < 0.5 {
                    let s = layout.blockSize * 0.24
                    for k in 0..<3 {
                        let dir = Double(k) - 1
                        let px = block.rect.midX + dir * layout.blockSize * (0.4 + since * 4)
                        let py = block.rect.maxY + lift - layout.blockSize * (since * 3.2 - since * since * 9)
                        context.fill(Path(CGRect(x: px - s / 2, y: py - s / 2, width: s, height: s)),
                                     with: .color(c.top.opacity(1 - since * 2)))
                    }
                }
            }
        }
        .frame(width: layout.size.width, height: layout.size.height + layout.blockSize * 0.4)
        .accessibilityLabel(Text(verbatim: "Square War"))
    }

    private func bounce(_ p: Double) -> Double {
        if p < 0.72 { let q = p / 0.72; return q * q }
        let q = (p - 0.86) / 0.14
        return 1 - 0.06 * (1 - q * q)
    }

    private func tick(_ t: Double, layout: VoxelLogoLayout) {
        guard !reduceMotion else { return }
        let landed = layout.blocks.filter { t - $0.delay > 0.32 }.count
        if landed > playedBlocks {
            if landed - playedBlocks >= 6 || landed == layout.blocks.count {
                AudioEngine.shared.play(.splashBlock, volume: 0.5)
                playedBlocks = landed
            }
        }
        if playedBlocks == layout.blocks.count && playedBlocks > 0 {
            playedBlocks += 1
            AudioEngine.shared.play(.splashBoom, volume: 0.6)
        }
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        onFinish()
    }
}

/// Faint square grid behind the splash and the menus.
nonisolated struct GridPattern: Shape {
    var spacing: CGFloat = 32

    func path(in rect: CGRect) -> Path {
        var p = Path()
        var x: CGFloat = 0
        while x <= rect.width {
            p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: rect.height)); x += spacing
        }
        var y: CGFloat = 0
        while y <= rect.height {
            p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: rect.width, y: y)); y += spacing
        }
        return p
    }
}
