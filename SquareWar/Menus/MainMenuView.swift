//
//  MainMenuView.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI

enum MenuPanel: String, Identifiable {
    case play, campaign, training, editor, profile, arsenal, network, stats, settings, about
    var id: String { rawValue }
}

/// Main menu: the logo and the buttons over a slowly orbiting view of the map.
struct MainMenuView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(AppRouter.self) private var router
    @Environment(\.colorScheme) private var scheme
    @State private var showcase = MenuShowcase()
    @State private var panel: MenuPanel?
    @State private var appeared = false
    @State private var worldReady = false
    @State private var lastMatch: GameConfig?

    var body: some View {
        GeometryReader { proxy in
            let compact = proxy.size.height < 560
            ZStack(alignment: .leading) {
                MetalView(driver: showcase, preferredFPS: 60)
                    .ignoresSafeArea()
                    .opacity(worldReady ? 1 : 0)
                    .animation(.easeIn(duration: 1.2), value: worldReady)
                scrim
                HStack(alignment: .center, spacing: 28) {
                    ScrollView(.vertical) {
                        menuColumn(compact: compact)
                            .frame(minHeight: proxy.size.height - (compact ? 24 : 80))
                    }
                    .scrollIndicators(.hidden)
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(width: compact ? 260 : 320)
                    Spacer(minLength: 0)
                    if let panel {
                        panelView(panel)
                            .frame(maxWidth: 600, maxHeight: proxy.size.height - (compact ? 24 : 80))
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                            .id(panel)
                    }
                }
                .padding(.horizontal, compact ? 24 : 56)
                .padding(.vertical, compact ? 12 : 40)
                footer
                playerChip(compact: compact)
            }
        }
        .background(Palette.ink)
        // Watched here and not in the lobby panel: a guest who closed the panel still joins when the host starts.
        .onChange(of: NetworkService.shared.pendingStart) { _, start in
            guard let start, let role = NetworkService.shared.role else { return }
            NetworkLobbyView.launch(start, role: role, router: router)
        }
        .task {
            let world = await MapStore.shared.showcase()
            showcase.world = world
            worldReady = true
        }
        .onAppear {
            AudioEngine.shared.startMusic()
            lastMatch = LastMatch.config
            withAnimation(.spring(response: 0.7, dampingFraction: 0.85).delay(0.1)) { appeared = true }
            GameCenter.shared.showAccessPoint(true)
        }
        .onDisappear { GameCenter.shared.showAccessPoint(false) }
    }

    private var scrim: some View {
        let base = scheme == .dark ? Palette.ink : Palette.paper
        return ZStack {
            LinearGradient(stops: [.init(color: base.opacity(0.92), location: 0),
                                   .init(color: base.opacity(0.55), location: 0.38),
                                   .init(color: base.opacity(0.05), location: 0.7),
                                   .init(color: base.opacity(panel == nil ? 0 : 0.45), location: 1)],
                           startPoint: .leading, endPoint: .trailing)
            LinearGradient(colors: [.clear, base.opacity(0.6)], startPoint: .center, endPoint: .bottom)
        }
        .ignoresSafeArea()
        .animation(.easeInOut(duration: 0.35), value: panel)
    }

    private func menuColumn(compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: compact ? 10 : 16) {
            HStack(alignment: .center, spacing: compact ? 10 : 14) {
                AppIconBadge(size: compact ? 46 : 64)
                    .rotationEffect(.degrees(appeared ? 0 : -14))
                    .scaleEffect(appeared ? 1 : 0.6)
                VoxelLogoView(width: compact ? 200 : 240)
            }
            .opacity(appeared ? 1 : 0)
            .offset(y: appeared ? 0 : -20)
            Text("splash.tagline")
                .font(.system(compact ? .caption : .callout, design: .rounded, weight: .heavy))
                .tracking(3)
                .textCase(.uppercase)
                .foregroundStyle(Palette.amber)
                .padding(.bottom, compact ? 4 : 14)
            if let lastMatch, panel == nil {
                replayButton(lastMatch, compact: compact)
                    .opacity(appeared ? 1 : 0)
                    .offset(x: appeared ? 0 : -40)
                    .transition(.opacity)
            }
            ForEach(Array(entries.enumerated()), id: \.offset) { index, entry in
                Button {
                    AudioEngine.shared.play(.uiClick)
                    entry.action()
                } label: {
                    HStack(spacing: 12) {
                        Image(systemName: entry.symbol).frame(width: 22)
                        Text(entry.title)
                        Spacer(minLength: 0)
                        if entry.panel != nil && panel == entry.panel {
                            Image(systemName: "chevron.right").font(.caption.weight(.heavy))
                        }
                    }
                }
                .buttonStyle(VoxelButtonStyle(kind: index == 0 ? .primary : .secondary, compact: compact))
                .keyboardShortcut(index == 0 ? .defaultAction : nil)
                .opacity(appeared ? 1 : 0)
                .offset(x: appeared ? 0 : -40)
                .animation(.spring(response: 0.55, dampingFraction: 0.8).delay(0.15 + Double(index) * 0.06), value: appeared)
            }
        }
    }

    /// One click to play the last quick match again, with its mode and map.
    private func replayButton(_ config: GameConfig, compact: Bool) -> some View {
        Button {
            AudioEngine.shared.play(.uiClick)
            router.start(config)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "arrow.clockwise").frame(width: 22)
                VStack(alignment: .leading, spacing: 1) {
                    Text("menu.playAgain")
                    HStack(spacing: 4) {
                        Text(config.mode.titleKey)
                        Text(verbatim: "·")
                        Text(LocalizedStringKey(config.map.titleKey))
                    }
                    .font(.system(size: compact ? 9 : 10, weight: .heavy, design: .rounded))
                    .foregroundStyle(Palette.amber)
                }
                Spacer(minLength: 0)
                Image(systemName: config.mode.symbol).font(.caption.weight(.heavy)).foregroundStyle(Palette.amber)
            }
        }
        .buttonStyle(VoxelButtonStyle(kind: .secondary, compact: compact))
        .keyboardShortcut("r", modifiers: .command)
        .accessibilityHint(Text(config.mode.titleKey))
    }

    /// The player's avatar, name and level in the top corner; opens the profile.
    private func playerChip(compact: Bool) -> some View {
        let progress = Progression.shared
        let l = Progression.level(forXP: progress.data.xp)
        return VStack {
            HStack {
                Spacer()
                Button {
                    AudioEngine.shared.play(.uiClick)
                    toggle(.profile)
                } label: {
                    HStack(spacing: 10) {
                        AvatarView(avatar: progress.selectedAvatar)
                            .frame(width: compact ? 26 : 32, height: compact ? 26 : 32)
                            .padding(5)
                            .background(.black.opacity(0.35), in: PixelCornerShape(step: 3))
                        VStack(alignment: .leading, spacing: 3) {
                            Text(verbatim: settings.playerName)
                                .font(.system(compact ? .caption : .callout, design: .rounded, weight: .heavy))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            ZStack(alignment: .leading) {
                                Rectangle().fill(.white.opacity(0.18))
                                Rectangle().fill(Palette.accentGradient)
                                    .frame(width: (compact ? 90 : 120) * progress.levelProgress)
                            }
                            .frame(width: compact ? 90 : 120, height: 4)
                        }
                        Text(verbatim: "\(l.level)")
                            .font(.system(compact ? .callout : .title3, design: .rounded, weight: .heavy))
                            .foregroundStyle(Palette.ink)
                            .frame(minWidth: compact ? 30 : 38, minHeight: compact ? 30 : 38)
                            .background(Palette.accentGradient, in: PixelCornerShape(step: 3))
                    }
                    .padding(6)
                    .padding(.leading, 2)
                    .background(CardBackground(card: progress.selectedCard).opacity(0.9).clipShape(PixelCornerShape(step: 4)))
                    .overlay(PixelCornerShape(step: 4).strokeBorder(.white.opacity(0.18), lineWidth: 1))
                    .shadow(color: .black.opacity(0.3), radius: 10, y: 4)
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .combine)
                .accessibilityLabel(Text(verbatim: settings.playerName))
                .accessibilityValue(Text(String(format: L10n.string("profile.level"), l.level, Progression.maxLevel)))
            }
            Spacer()
        }
        .padding(.leading, compact ? 16 : 24)
        // Room for the Game Center button, which sits in the same corner.
        .padding(.trailing, (compact ? 16 : 24) + (GameCenter.shared.isSignedIn ? 64 : 0))
        .padding(.top, compact ? 10 : 18)
        .opacity(panel == nil && appeared ? 1 : 0)
        .allowsHitTesting(panel == nil)
        .animation(.easeInOut(duration: 0.3), value: panel)
    }

    private struct Entry {
        let title: LocalizedStringKey
        let symbol: String
        let panel: MenuPanel?
        let action: () -> Void
    }

    private var entries: [Entry] {
        var list: [Entry] = [
            Entry(title: "menu.play", symbol: "play.fill", panel: .play) { toggle(.play) },
            Entry(title: "menu.campaign", symbol: "flag.checkered", panel: .campaign) { toggle(.campaign) },
            Entry(title: "menu.training", symbol: "graduationcap.fill", panel: .training) { toggle(.training) },
            Entry(title: "menu.editor", symbol: "hammer.fill", panel: .editor) { toggle(.editor) },
            Entry(title: "menu.aimLab", symbol: "target", panel: nil) { router.start(GameConfig(mode: .aimLab, map: .aimRange)) },
            Entry(title: "menu.network", symbol: "wifi", panel: .network) { toggle(.network) },
            Entry(title: "menu.profile", symbol: "person.crop.square.fill", panel: .profile) { toggle(.profile) },
            Entry(title: "menu.arsenal", symbol: "shield.lefthalf.filled", panel: .arsenal) { toggle(.arsenal) },
            Entry(title: "menu.stats", symbol: "chart.bar.fill", panel: .stats) { toggle(.stats) },
            Entry(title: "menu.settings", symbol: "gearshape.fill", panel: .settings) { toggle(.settings) },
            Entry(title: "menu.about", symbol: "info.circle.fill", panel: .about) { toggle(.about) }
        ]
        #if os(macOS)
        list.append(Entry(title: "menu.quit", symbol: "power", panel: nil) { NSApp.terminate(nil) })
        #endif
        return list
    }

    private func toggle(_ target: MenuPanel) {
        withAnimation(.spring(response: 0.45, dampingFraction: 0.86)) {
            panel = panel == target ? nil : target
        }
    }

    @ViewBuilder
    private func panelView(_ panel: MenuPanel) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                SectionHeader(key: panelTitle(panel))
                Spacer()
                Button {
                    AudioEngine.shared.play(.uiBack)
                    withAnimation(.spring(response: 0.4, dampingFraction: 0.9)) { self.panel = nil }
                } label: {
                    Image(systemName: "xmark").font(.callout.weight(.bold)).frame(width: 30, height: 30)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.cancelAction)
                .accessibilityLabel(Text("common.close"))
            }
            .padding(.bottom, 14)
            switch panel {
            case .play: PlayMenuView()
            case .campaign: CampaignView()
            case .editor: MapEditorView()
            case .training: TrainingView()
            case .profile: ProfileView()
            case .arsenal: ArsenalView()
            case .network: NetworkLobbyView()
            case .stats: StatsView()
            case .settings: SettingsView()
            case .about: AboutView()
            }
        }
        .glassPanel()
    }

    private func panelTitle(_ panel: MenuPanel) -> LocalizedStringKey {
        switch panel {
        case .play: "menu.play"
        case .campaign: "menu.campaign"
        case .editor: "menu.editor"
        case .training: "menu.training"
        case .profile: "menu.profile"
        case .arsenal: "menu.arsenal"
        case .network: "menu.network"
        case .stats: "menu.stats"
        case .settings: "menu.settings"
        case .about: "menu.about"
        }
    }

    private var footer: some View {
        VStack {
            Spacer()
            HStack(alignment: .bottom) {
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text(verbatim: "v\(AppInfo.version) (\(AppInfo.build))")
                        .font(.system(.caption2, design: .monospaced))
                        .foregroundStyle(.secondary)
                    Text(verbatim: "Developed by David Arsénio Martins")
                        .font(.system(.caption2, design: .rounded, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
                .padding(18)
            }
        }
        .allowsHitTesting(false)
        .opacity(panel == nil ? 1 : 0)
    }
}

enum AppInfo {
    static var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0" }
    static var build: String { Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "1" }
}
