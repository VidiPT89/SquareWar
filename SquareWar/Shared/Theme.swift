//
//  Theme.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI

/// Brand colours: black #101010, dark grey #1B1B1B, orange #FF7A00, burnt yellow #E5A100, white and light grey #E8E8E8.
enum Palette {
    static let amber = Color(red: 1, green: 0.478, blue: 0)
    static let gold = Color(red: 0.898, green: 0.631, blue: 0)
    static let ember = Color(red: 0.86, green: 0.36, blue: 0.08)
    static let ink = Color(red: 0.063, green: 0.063, blue: 0.063)
    static let night = Color(red: 0.106, green: 0.106, blue: 0.106)
    static let sand = Color(red: 0.95, green: 0.89, blue: 0.76)
    static let paper = Color(red: 0.97, green: 0.95, blue: 0.9)
    static let health = Color(red: 0.36, green: 0.92, blue: 0.45)
    static let danger = Color(red: 1, green: 0.27, blue: 0.22)
    static let success = Color(red: 0.36, green: 0.92, blue: 0.45)
    static let armor = Color(red: 0.36, green: 0.7, blue: 1)
    static let counterTerrorist = Color(red: 0.3, green: 0.58, blue: 1)
    /// Shadow Unit: red and brown, kept apart from the orange accent.
    static let terrorist = Color(red: 0.84, green: 0.33, blue: 0.24)
    static let accentGradient = LinearGradient(colors: [gold, amber], startPoint: .topLeading, endPoint: .bottomTrailing)
}

/// Rectangle whose corners are cut in pixel steps, the signature shape of the interface.
nonisolated struct PixelCornerShape: InsettableShape {
    var step: CGFloat = 4
    var inset: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: inset, dy: inset)
        let s = min(step, r.width / 4, r.height / 4)
        var p = Path()
        p.move(to: CGPoint(x: r.minX + 2 * s, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - 2 * s, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - 2 * s, y: r.minY + s))
        p.addLine(to: CGPoint(x: r.maxX - s, y: r.minY + s))
        p.addLine(to: CGPoint(x: r.maxX - s, y: r.minY + 2 * s))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY + 2 * s))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - 2 * s))
        p.addLine(to: CGPoint(x: r.maxX - s, y: r.maxY - 2 * s))
        p.addLine(to: CGPoint(x: r.maxX - s, y: r.maxY - s))
        p.addLine(to: CGPoint(x: r.maxX - 2 * s, y: r.maxY - s))
        p.addLine(to: CGPoint(x: r.maxX - 2 * s, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + 2 * s, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + 2 * s, y: r.maxY - s))
        p.addLine(to: CGPoint(x: r.minX + s, y: r.maxY - s))
        p.addLine(to: CGPoint(x: r.minX + s, y: r.maxY - 2 * s))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY - 2 * s))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + 2 * s))
        p.addLine(to: CGPoint(x: r.minX + s, y: r.minY + 2 * s))
        p.addLine(to: CGPoint(x: r.minX + s, y: r.minY + s))
        p.addLine(to: CGPoint(x: r.minX + 2 * s, y: r.minY + s))
        p.closeSubpath()
        return p
    }

    func inset(by amount: CGFloat) -> PixelCornerShape {
        var copy = self
        copy.inset += amount
        return copy
    }
}

/// Main menu button: pixel corners, amber when primary, glass when secondary, lifts on hover.
struct VoxelButtonStyle: ButtonStyle {
    enum Kind { case primary, secondary, destructive }
    var kind: Kind = .secondary
    var compact = false

    func makeBody(configuration: Configuration) -> some View {
        VoxelButtonBody(configuration: configuration, kind: kind, compact: compact)
    }
}

private struct VoxelButtonBody: View {
    let configuration: ButtonStyle.Configuration
    let kind: VoxelButtonStyle.Kind
    let compact: Bool
    @State private var hovering = false
    @Environment(\.isEnabled) private var enabled
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        configuration.label
            .font(.system(compact ? .callout : .headline, design: .rounded, weight: .bold))
            .textCase(.uppercase)
            .tracking(1.2)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, compact ? 14 : 18)
            .frame(minHeight: compact ? 38 : 50)
            .foregroundStyle(foreground)
            .background(background, in: PixelCornerShape(step: compact ? 3 : 4))
            .overlay(PixelCornerShape(step: compact ? 3 : 4).strokeBorder(border, lineWidth: 1.5))
            .shadow(color: kind == .primary ? Palette.amber.opacity(hovering ? 0.55 : 0.25) : .black.opacity(0.15), radius: hovering ? 14 : 6, y: 3)
            .scaleEffect(configuration.isPressed ? 0.97 : (hovering ? 1.02 : 1))
            .offset(x: hovering && kind != .primary ? 4 : 0)
            .opacity(enabled ? 1 : 0.45)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: hovering)
            .animation(.spring(response: 0.2, dampingFraction: 0.6), value: configuration.isPressed)
            .onHover { hovering = $0 && enabled }
            .contentShape(PixelCornerShape(step: 4))
    }

    private var foreground: Color {
        switch kind {
        case .primary: Palette.ink
        case .destructive: .white
        case .secondary: scheme == .dark ? .white : Palette.ink
        }
    }

    private var background: AnyShapeStyle {
        switch kind {
        case .primary: AnyShapeStyle(Palette.accentGradient)
        case .destructive: AnyShapeStyle(Palette.danger.gradient)
        case .secondary:
            AnyShapeStyle(scheme == .dark
                          ? Color.white.opacity(hovering ? 0.16 : 0.08)
                          : Color.white.opacity(hovering ? 0.95 : 0.75))
        }
    }

    private var border: Color {
        switch kind {
        case .primary: Palette.gold.opacity(0.9)
        case .destructive: Palette.danger.opacity(0.9)
        case .secondary: hovering ? Palette.amber.opacity(0.8) : (scheme == .dark ? Color.white.opacity(0.14) : Palette.ink.opacity(0.12))
        }
    }
}

/// Frosted panel with pixel corners, used by the menus and the in-game overlays.
struct GlassPanel: ViewModifier {
    var padding: CGFloat = 22
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(.ultraThinMaterial, in: PixelCornerShape(step: 6))
            .background((scheme == .dark ? Palette.night.opacity(0.55) : Palette.paper.opacity(0.55)), in: PixelCornerShape(step: 6))
            .overlay(PixelCornerShape(step: 6).strokeBorder(scheme == .dark ? Color.white.opacity(0.1) : Palette.ink.opacity(0.08), lineWidth: 1))
            .shadow(color: .black.opacity(scheme == .dark ? 0.4 : 0.12), radius: 24, y: 10)
    }
}

extension View {
    func glassPanel(padding: CGFloat = 22) -> some View { modifier(GlassPanel(padding: padding)) }
}

/// Section title with a small amber block, the heading style of every menu.
struct SectionHeader: View {
    let key: LocalizedStringKey

    var body: some View {
        HStack(spacing: 10) {
            Rectangle().fill(Palette.accentGradient).frame(width: 8, height: 8)
            Text(key)
                .font(.system(.caption, design: .rounded, weight: .heavy))
                .textCase(.uppercase)
                .tracking(2)
                .foregroundStyle(.secondary)
        }
    }
}

/// Small pill label ("Coming soon", "New").
struct Badge: View {
    let key: LocalizedStringKey
    var color: Color = Palette.amber

    var body: some View {
        Text(key)
            .font(.system(size: 10, weight: .heavy, design: .rounded))
            .textCase(.uppercase)
            .tracking(1)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .foregroundStyle(color)
            .background(color.opacity(0.15), in: PixelCornerShape(step: 2))
    }
}

/// The app icon inside the game: the same artwork as the home screen, cut with pixel corners,
/// with a thin amber rim and an optional glow.
struct AppIconBadge: View {
    var size: CGFloat = 64
    var glow = true

    var body: some View {
        // Same shape as the icon on the Home Screen and in the App Store:
        // Apple's continuous rounded square, with the artwork untouched.
        let shape = RoundedRectangle(cornerRadius: size * 0.2237, style: .continuous)
        Image("AppLogo")
            .resizable()
            .interpolation(.high)
            .aspectRatio(contentMode: .fill)
            .frame(width: size, height: size)
            .clipShape(shape)
            .shadow(color: glow ? Palette.amber.opacity(0.35) : .clear, radius: size * 0.2)
            .shadow(color: .black.opacity(0.35), radius: size * 0.06, y: size * 0.04)
            .accessibilityLabel(Text(verbatim: "Square War"))
    }
}

/// Credits shown on the splash, in Settings and on the About screen.
struct CreditsView: View {
    var compact = false

    var body: some View {
        VStack(spacing: compact ? 3 : 6) {
            Text(verbatim: "Developed by David Arsénio Martins")
                .font(.system(compact ? .caption2 : .footnote, design: .rounded, weight: .semibold))
                .foregroundStyle(.secondary)
            HStack(spacing: 14) {
                if let site = URL(string: "https://ividi.dev/") {
                    Link(destination: site) { Text(verbatim: "https://ividi.dev/") }
                }
                if let github = URL(string: "https://github.com/VidiPT89/") {
                    Link(destination: github) { Text(verbatim: "https://github.com/VidiPT89/") }
                }
            }
            .font(.system(compact ? .caption2 : .caption, design: .monospaced, weight: .medium))
            .tint(Palette.amber)
        }
    }
}
