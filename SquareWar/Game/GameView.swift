//
//  GameView.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI

/// A match on screen: the Metal view, the HUD and the overlays (buy, pause, results).
struct GameView: View {
    let config: GameConfig
    @Environment(AppRouter.self) private var router
    @Environment(AppSettings.self) private var settings
    @Environment(\.scenePhase) private var scenePhase
    @State private var session: GameSession?
    @State private var renderFailed = false

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let session {
                MetalView(driver: session, preferredFPS: settings.effectiveFPS, renderScale: settings.renderScale,
                          onMouseDown: { session.capturePointer() },
                          onFPS: { session.hud.set(\.fps, $0) },
                          onUnavailable: { renderFailed = true })
                    .ignoresSafeArea()
                HUDView(session: session)
                #if os(iOS)
                PointerLockAnchor(locked: !session.hud.paused && !session.hud.buyOpen && session.hud.aimResult == nil
                                  && session.hud.matchResult == nil && !session.hud.loading)
                    .frame(width: 0, height: 0)
                    .allowsHitTesting(false)
                if !session.hud.paused && !session.hud.buyOpen && session.hud.aimResult == nil && session.hud.matchResult == nil && !session.hud.loading {
                    TouchControlsView(session: session)
                }
                #endif
                if session.hud.buyOpen {
                    Color.black.opacity(0.25).ignoresSafeArea()
                        .onTapGesture { session.toggleBuy() }
                    BuyMenuView(session: session)
                        .padding(30)
                        .transition(.scale(scale: 0.94).combined(with: .opacity))
                }
                if session.hud.paused {
                    PauseMenuView(session: session, onLeave: leave)
                        .transition(.opacity)
                }
                if let result = session.hud.matchResult {
                    MatchResultView(result: result, onAgain: config.network == nil ? { session.restart() } : nil, onLeave: leave)
                        .transition(.opacity)
                }
                if let toast = Progression.shared.toast {
                    VStack { AchievementToast(achievement: toast).padding(.top, 70); Spacer() }
                        .allowsHitTesting(false)
                        .task(id: toast) {
                            try? await Task.sleep(for: .seconds(3.5))
                            Progression.shared.toast = nil
                        }
                }
                if let result = session.hud.aimResult {
                    AimLabResultsView(result: result, onAgain: { session.restart() }, onLeave: leave)
                        .transition(.opacity)
                }
            }
            if renderFailed {
                LoadFailedView(onBack: leave)
            } else if session?.hud.loading ?? true {
                LoadingView(config: config)
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.25), value: session?.hud.buyOpen)
        .animation(.easeInOut(duration: 0.25), value: session?.hud.paused)
        .animation(.easeInOut(duration: 0.5), value: session?.hud.loading)
        .animation(.spring(response: 0.4), value: Progression.shared.toast)
        .task {
            let world: World
            if let id = config.customMap, let custom = CustomMapStore.shared.map(id) {
                world = await Task.detached(priority: .userInitiated) { custom.makeWorld() }.value
            } else {
                world = await MapStore.shared.fresh(config.map)
            }
            let s = GameSession(config: config, world: world)
            s.start()
            session = s
        }
        .onDisappear { session?.shutdown() }
        .onChange(of: scenePhase) { old, phase in
            guard let session else { return }
            if phase == .background {
                session.suspend()
            } else if phase == .inactive, old == .active, !session.paused, !session.hud.loading, config.network == nil {
                // Control Centre or a notification: pause, but a network match keeps running for the others.
                session.togglePause()
            } else if phase == .active, old == .background {
                session.resumeFromBackground()
            }
        }
        #if os(iOS)
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        // A swipe from an edge in the heat of a match should not go to the Home Screen or open Control Centre at once.
        .defersSystemGestures(on: .all)
        #endif
    }

    private func leave() {
        session?.shutdown()
        if config.network != nil { NetworkService.shared.stop() }
        AudioEngine.shared.startMusic()
        router.showMenu()
    }
}

/// Shown while the map is built and meshed.
private struct LoadingView: View {
    let config: GameConfig
    @State private var tip = Int.random(in: 1...8)

    var body: some View {
        ZStack {
            Palette.ink.ignoresSafeArea()
            GridPattern().stroke(Color.white.opacity(0.04), lineWidth: 1).ignoresSafeArea()
            VStack(spacing: 22) {
                MapThumbnail(map: config.map)
                    .frame(width: 280, height: 150)
                    .clipShape(PixelCornerShape(step: 6))
                    .overlay(PixelCornerShape(step: 6).strokeBorder(Palette.amber.opacity(0.6), lineWidth: 2))
                Text(config.customMap.flatMap { CustomMapStore.shared.map($0)?.name }.map { LocalizedStringKey(stringLiteral: $0) } ?? LocalizedStringKey(config.map.titleKey))
                    .font(.system(size: 30, weight: .heavy, design: .rounded))
                    .textCase(.uppercase)
                    .tracking(2)
                    .foregroundStyle(.white)
                Text(config.mode.titleKey)
                    .font(.system(.callout, design: .rounded, weight: .heavy))
                    .textCase(.uppercase)
                    .tracking(3)
                    .foregroundStyle(Palette.amber)
                BlockLoader()
                Text(LocalizedStringKey("tip." + String(tip)))
                    .font(.callout)
                    .foregroundStyle(.white.opacity(0.7))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 420)
            }
            .padding()
            VStack {
                Spacer()
                HStack(spacing: 10) {
                    AppIconBadge(size: 34, glow: false)
                    Text(verbatim: "SQUARE WAR")
                        .font(.system(.caption, design: .rounded, weight: .heavy))
                        .tracking(3)
                        .foregroundStyle(.white.opacity(0.6))
                    Spacer()
                }
                .padding(20)
            }
            .ignoresSafeArea(edges: .bottom)
        }
        .environment(\.colorScheme, .dark)
    }
}

/// Three blocks hopping in turn.
struct BlockLoader: View {
    var body: some View {
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            HStack(spacing: 8) {
                ForEach(0..<3, id: \.self) { i in
                    let phase = (t * 2.4 - Double(i) * 0.25).truncatingRemainder(dividingBy: 1)
                    let hop = max(0, sin(phase * .pi * 2)) * 12
                    Rectangle()
                        .fill(i == 1 ? Palette.amber : Palette.sand)
                        .frame(width: 16, height: 16)
                        .offset(y: -hop)
                }
            }
            .frame(height: 32)
        }
    }
}

/// Shown when the map cannot be drawn on this device: a clear message and the way back, never a black screen.
private struct LoadFailedView: View {
    let onBack: () -> Void

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 40, weight: .heavy))
                .foregroundStyle(Palette.amber)
            Text("load.fail")
                .font(.system(.title3, design: .rounded, weight: .heavy))
                .multilineTextAlignment(.center)
            Text("load.fail.detail")
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
            Button("common.back", action: onBack)
                .buttonStyle(VoxelButtonStyle(kind: .primary))
        }
        .padding(30)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.night.ignoresSafeArea())
        .foregroundStyle(.white)
    }
}
