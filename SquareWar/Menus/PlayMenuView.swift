//
//  PlayMenuView.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI

/// Mode and map selection before a match.
struct PlayMenuView: View {
    @Environment(AppRouter.self) private var router
    @State private var mode: GameMode = .freeTraining
    @State private var map: MapID = .sandstoneCitadel
    @State private var team: TeamChoice = .auto
    @State private var bots = 5
    @State private var length: MatchLength = .short
    private var settings: AppSettings { AppSettings.shared }

    private let columns = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                SectionHeader(key: "play.mode")
                LazyVGrid(columns: columns, spacing: 10) {
                    ForEach(GameMode.allCases) { m in
                        ModeCard(mode: m, selected: m == mode) {
                            guard m.isAvailable else {
                                AudioEngine.shared.play(.deny)
                                return
                            }
                            AudioEngine.shared.play(.uiClick)
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                mode = m
                                map = m.defaultMap
                                if m == .freeForAll { bots = max(bots, 2) }
                            }
                        }
                    }
                }
                SectionHeader(key: "play.map")
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(mode.maps) { m in
                            MapCard(map: m, selected: m == map, enabled: allowed(m)) {
                                AudioEngine.shared.play(allowed(m) ? .uiClick : .deny)
                                if allowed(m) { map = m }
                            }
                        }
                    }
                    .padding(.vertical, 2)
                }
                if mode.hasBots { matchOptions }
                Text(mode.detailKey)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button {
                    AudioEngine.shared.play(.uiClick)
                    router.start(GameConfig(mode: mode, map: map, team: team, botsPerTeam: bots,
                                            difficulty: settings.botDifficulty, length: length))
                } label: {
                    Label("play.start", systemImage: "play.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(VoxelButtonStyle(kind: .primary))
            }
        }
        .scrollIndicators(.hidden)
    }

    private func allowed(_ m: MapID) -> Bool { mode.maps.contains(m) }

    @ViewBuilder private var matchOptions: some View {
        @Bindable var settings = settings
        SectionHeader(key: "play.options")
        VStack(spacing: 10) {
            if mode.hasTeams && !mode.squadOnly {
                OptionRow(key: "play.team") {
                    Picker("play.team", selection: $team) {
                        ForEach(TeamChoice.allCases) { Text(LocalizedStringKey($0.titleKey)).tag($0) }
                    }
                }
            }
            OptionRow(key: "play.difficulty") {
                Picker("play.difficulty", selection: $settings.botDifficulty) {
                    ForEach(BotDifficulty.allCases) { Text(LocalizedStringKey($0.titleKey)).tag($0) }
                }
            }
            if mode != .wingman {
                OptionRow(key: "play.players") {
                    Stepper(value: $bots, in: mode == .freeForAll ? 2...5 : 1...5) {
                        if mode == .freeForAll {
                            Text(String(format: L10n.string("play.playersFFA"), bots * 2)).monospacedDigit()
                        } else if mode == .survival {
                            Text(String(format: L10n.string("play.squad"), bots)).monospacedDigit()
                        } else {
                            Text(verbatim: "\(bots) vs \(bots)").monospacedDigit()
                        }
                    }
                    .accessibilityValue(Text(verbatim: "\(mode == .freeForAll ? bots * 2 : bots)"))
                }
            }
            if mode.isRoundBased {
                OptionRow(key: "play.length") {
                    Picker("play.length", selection: $length) {
                        ForEach(MatchLength.allCases) { Text(LocalizedStringKey($0.titleKey)).tag($0) }
                    }
                }
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }
}

private struct ModeCard: View {
    let mode: GameMode
    let selected: Bool
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Image(systemName: mode.symbol)
                        .font(.title3.weight(.bold))
                        .foregroundStyle(mode.isAvailable ? Palette.amber : .secondary)
                    Spacer()
                    if !mode.isAvailable { Badge(key: "common.comingSoon", color: .secondary) }
                    else if selected { Image(systemName: "checkmark.circle.fill").foregroundStyle(Palette.amber) }
                }
                Text(mode.titleKey)
                    .font(.system(.headline, design: .rounded, weight: .bold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(12)
            .frame(maxWidth: .infinity, minHeight: 78, alignment: .topLeading)
            .background(selected ? Palette.amber.opacity(0.16) : Color.primary.opacity(hovering ? 0.08 : 0.04), in: PixelCornerShape(step: 4))
            .overlay(PixelCornerShape(step: 4).strokeBorder(selected ? Palette.amber : Color.primary.opacity(0.08), lineWidth: selected ? 2 : 1))
            .opacity(mode.isAvailable ? 1 : 0.6)
            .scaleEffect(hovering && mode.isAvailable ? 1.02 : 1)
            .animation(.spring(response: 0.25), value: hovering)
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct MapCard: View {
    let map: MapID
    let selected: Bool
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                MapThumbnail(map: map)
                    .frame(width: 150, height: 84)
                    .clipShape(PixelCornerShape(step: 3))
                    .overlay(alignment: .topTrailing) {
                        if !enabled { Image(systemName: "lock.fill").font(.caption).padding(6).foregroundStyle(.white) }
                    }
                Text(LocalizedStringKey(map.titleKey))
                    .font(.system(.caption, design: .rounded, weight: .bold))
                    .lineLimit(1)
            }
            .padding(6)
            .background(selected ? Palette.amber.opacity(0.18) : .clear, in: PixelCornerShape(step: 4))
            .overlay(PixelCornerShape(step: 4).strokeBorder(selected ? Palette.amber : .clear, lineWidth: 2))
            .opacity(enabled ? 1 : 0.5)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityValue(enabled ? Text("") : Text("profile.locked"))
    }
}

/// A small pixel-art picture of each map, drawn from its palette.
struct MapThumbnail: View {
    let map: MapID

    var body: some View {
        Canvas { context, size in
            let palette = colors
            let cell: CGFloat = 6
            let cols = Int(size.width / cell) + 1, rows = Int(size.height / cell) + 1
            for y in 0..<rows {
                for x in 0..<cols {
                    let h = Hash.unit(x, y, seed: map.rawValue.count * 7)
                    let horizon = CGFloat(y) / CGFloat(rows)
                    let color: Color
                    if horizon < 0.42 { color = palette.sky.opacity(0.85 + Double(h) * 0.15) }
                    else if horizon < 0.62 { color = (h > 0.5 ? palette.wall : palette.wall.opacity(0.85)) }
                    else { color = h > 0.7 ? palette.accent : palette.ground }
                    context.fill(Path(CGRect(x: CGFloat(x) * cell, y: CGFloat(y) * cell, width: cell, height: cell)), with: .color(color))
                }
            }
        }
    }

    private var colors: (sky: Color, wall: Color, ground: Color, accent: Color) {
        switch map {
        case .sandstoneCitadel: (Color(red: 0.45, green: 0.66, blue: 0.92), Color(red: 0.86, green: 0.74, blue: 0.52), Color(red: 0.9, green: 0.8, blue: 0.56), Color(red: 0.8, green: 0.2, blue: 0.15))
        case .frostbyteStation: (Color(red: 0.7, green: 0.8, blue: 0.9), Color(red: 0.55, green: 0.6, blue: 0.66), Color(red: 0.95, green: 0.97, blue: 1), Color(red: 0.6, green: 0.85, blue: 0.95))
        case .harbor17: (Color(red: 0.55, green: 0.65, blue: 0.75), Color(red: 0.8, green: 0.35, blue: 0.2), Color(red: 0.35, green: 0.36, blue: 0.4), Color(red: 0.2, green: 0.45, blue: 0.7))
        case .blocktownOffice: (Color(red: 0.6, green: 0.7, blue: 0.85), Color(red: 0.8, green: 0.8, blue: 0.78), Color(red: 0.5, green: 0.5, blue: 0.52), Color(red: 0.6, green: 0.85, blue: 0.95))
        case .jungleRuins: (Color(red: 0.55, green: 0.75, blue: 0.7), Color(red: 0.45, green: 0.5, blue: 0.42), Color(red: 0.3, green: 0.5, blue: 0.22), Color(red: 0.45, green: 0.68, blue: 0.28))
        case .pixelArena: (Color(red: 0.25, green: 0.2, blue: 0.4), Color(red: 0.9, green: 0.3, blue: 0.5), Color(red: 0.2, green: 0.2, blue: 0.3), Color(red: 0.3, green: 0.9, blue: 0.9))
        case .metroLine: (Color(red: 0.3, green: 0.32, blue: 0.36), Color(red: 0.62, green: 0.62, blue: 0.6), Color(red: 0.42, green: 0.42, blue: 0.44), Color(red: 0.2, green: 0.4, blue: 0.85))
        case .millbrookVillage: (Color(red: 0.5, green: 0.7, blue: 0.95), Color(red: 0.92, green: 0.88, blue: 0.8), Color(red: 0.4, green: 0.62, blue: 0.3), Color(red: 0.75, green: 0.3, blue: 0.2))
        case .reactorPlant: (Color(red: 0.6, green: 0.64, blue: 0.7), Color(red: 0.7, green: 0.7, blue: 0.68), Color(red: 0.5, green: 0.5, blue: 0.5), Color(red: 0.95, green: 0.78, blue: 0.1))
        case .skylineRooftops: (Color(red: 0.95, green: 0.6, blue: 0.45), Color(red: 0.6, green: 0.35, blue: 0.3), Color(red: 0.35, green: 0.36, blue: 0.4), Color(red: 1, green: 0.48, blue: 0))
        case .aimRange: (Color(red: 0.95, green: 0.62, blue: 0.4), Color(red: 0.78, green: 0.78, blue: 0.76), Color(red: 0.34, green: 0.35, blue: 0.37), Color(red: 0.9, green: 0.22, blue: 0.2))
        }
    }
}

struct OptionRow<Content: View>: View {
    let key: LocalizedStringKey
    @ViewBuilder var content: Content

    var body: some View {
        HStack(spacing: 12) {
            Text(key)
                .font(.system(.subheadline, design: .rounded, weight: .semibold))
                .frame(minWidth: 90, alignment: .leading)
            content.frame(maxWidth: .infinity, alignment: .trailing)
        }
        .padding(10)
        .background(Color.primary.opacity(0.04), in: PixelCornerShape(step: 4))
    }
}
