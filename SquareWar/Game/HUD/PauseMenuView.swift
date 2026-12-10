//
//  PauseMenuView.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI

struct PauseMenuView: View {
    let session: GameSession
    let onLeave: () -> Void
    @State private var showSettings = false
    @State private var confirmLeave = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            HStack(alignment: .top, spacing: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 12) {
                        AppIconBadge(size: 48, glow: false)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("pause.title")
                                .font(.system(size: 28, weight: .heavy, design: .rounded))
                                .textCase(.uppercase)
                                .tracking(2)
                            Text(session.config.mode.titleKey)
                                .font(.system(.caption, design: .rounded, weight: .heavy))
                                .textCase(.uppercase)
                                .foregroundStyle(Palette.amber)
                        }
                    }
                    .padding(.bottom, session.hasMatch ? 0 : 8)
                    if session.hasMatch { matchStats.padding(.bottom, 8) }
                    Button { session.togglePause() } label: { Label("pause.resume", systemImage: "play.fill").frame(maxWidth: .infinity, alignment: .leading) }
                        .buttonStyle(VoxelButtonStyle(kind: .primary))
                    Button {
                        AudioEngine.shared.play(.uiClick)
                        withAnimation(.spring(response: 0.4, dampingFraction: 0.85)) { showSettings.toggle() }
                    } label: { Label("menu.settings", systemImage: "gearshape.fill").frame(maxWidth: .infinity, alignment: .leading) }
                        .buttonStyle(VoxelButtonStyle())
                    if session.canChangeTeam {
                        Button {
                            AudioEngine.shared.play(.uiClick)
                            session.changeTeam()
                        } label: { Label("pause.changeTeam", systemImage: "arrow.left.arrow.right").frame(maxWidth: .infinity, alignment: .leading) }
                            .buttonStyle(VoxelButtonStyle())
                    }
                    if session.config.network == nil {
                        Button { session.restart() } label: { Label("pause.restart", systemImage: "arrow.counterclockwise").frame(maxWidth: .infinity, alignment: .leading) }
                            .buttonStyle(VoxelButtonStyle())
                    }
                    Button {
                        AudioEngine.shared.play(.uiBack)
                        if session.hasMatch { confirmLeave = true } else { onLeave() }
                    } label: { Label("pause.leave", systemImage: "rectangle.portrait.and.arrow.right").frame(maxWidth: .infinity, alignment: .leading) }
                        .buttonStyle(VoxelButtonStyle(kind: .destructive))
                        .confirmationDialog("pause.leave.confirm", isPresented: $confirmLeave, titleVisibility: .visible) {
                            Button("pause.leave", role: .destructive) { onLeave() }
                        } message: {
                            Text("pause.leave.detail")
                        }
                }
                .frame(width: 270)
                .glassPanel()
                if showSettings {
                    SettingsView(inGame: true)
                        .frame(maxWidth: 520, maxHeight: 560)
                        .glassPanel()
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                }
            }
            .padding(24)
        }
        .environment(\.colorScheme, .dark)
    }

    /// The player's kills, deaths and assists so far, and the score in team modes.
    private var matchStats: some View {
        let line = session.playerLine
        return HStack(spacing: 0) {
            stat("score.kills", line.kills)
            stat("score.deaths", line.deaths)
            stat("score.assists", line.assists)
            if session.config.mode.hasTeams {
                VStack(spacing: 1) {
                    HStack(spacing: 4) {
                        Text(verbatim: "\(session.hud.scoreT)").foregroundStyle(Palette.terrorist)
                        Text(verbatim: ":")
                        Text(verbatim: "\(session.hud.scoreCT)").foregroundStyle(Palette.counterTerrorist)
                    }
                    .font(.system(.headline, design: .monospaced, weight: .heavy))
                    Text("pause.score")
                        .font(.system(size: 9, weight: .heavy, design: .rounded))
                        .textCase(.uppercase)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
            }
        }
        .padding(.vertical, 8)
        .background(Color.white.opacity(0.06), in: PixelCornerShape(step: 3))
        .accessibilityElement(children: .combine)
    }

    private func stat(_ key: LocalizedStringKey, _ value: Int) -> some View {
        VStack(spacing: 1) {
            Text(verbatim: "\(value)").font(.system(.headline, design: .rounded, weight: .heavy))
            Text(key)
                .font(.system(size: 9, weight: .heavy, design: .rounded))
                .textCase(.uppercase)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

struct AimLabResultsView: View {
    let result: AimLabResult
    let onAgain: () -> Void
    let onLeave: () -> Void
    @State private var appeared = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 18) {
                Text("aim.results")
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                    .textCase(.uppercase)
                    .tracking(2)
                if result.best {
                    Badge(key: "aim.newBest", color: Palette.gold)
                        .scaleEffect(appeared ? 1 : 0.4)
                }
                Text(verbatim: "\(result.score)")
                    .font(.system(size: 64, weight: .heavy, design: .rounded))
                    .foregroundStyle(Palette.accentGradient)
                    .contentTransition(.numericText(value: Double(appeared ? result.score : 0)))
                HStack(spacing: 10) {
                    StatTile(title: "stats.accuracy", value: "\(Int((result.accuracy * 100).rounded()))%", symbol: "scope")
                    StatTile(title: "aim.hits", value: "\(result.hits)", symbol: "target")
                    StatTile(title: "stats.reaction", value: result.reaction > 0 ? "\(Int(result.reaction * 1000)) ms" : "–", symbol: "timer")
                }
                .frame(width: 420)
                HStack(spacing: 12) {
                    Button(action: onAgain) { Label("aim.again", systemImage: "arrow.counterclockwise").frame(maxWidth: .infinity) }
                        .buttonStyle(VoxelButtonStyle(kind: .primary))
                    Button(action: onLeave) { Label("pause.leave", systemImage: "rectangle.portrait.and.arrow.right").frame(maxWidth: .infinity) }
                        .buttonStyle(VoxelButtonStyle())
                }
                .frame(width: 420)
            }
            .glassPanel(padding: 28)
            .scaleEffect(appeared ? 1 : 0.9)
            .opacity(appeared ? 1 : 0)
        }
        .environment(\.colorScheme, .dark)
        .onAppear { withAnimation(.spring(response: 0.5, dampingFraction: 0.75)) { appeared = true } }
    }
}
