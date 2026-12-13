//
//  HUDView.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI

/// Everything drawn over the 3D view during a match.
struct HUDView: View {
    let session: GameSession
    @Environment(AppSettings.self) private var settings

    private var hud: HUDModel { session.hud }

    var body: some View {
        GeometryReader { proxy in
            // The panels are laid out on a smaller or larger canvas, then scaled to fill the screen.
            let scale = CGFloat(settings.hudScale)
            let canvas = CGSize(width: proxy.size.width / scale, height: proxy.size.height / scale)
            let compact = canvas.height < 520
            ZStack {
                EffectOverlays(hud: hud)
                if hud.scoped { ScopeOverlay() }
                CrosshairLayer(hud: hud)
                    .opacity(hud.scoped || hud.dead ? 0 : 1)
                if let streak = hud.streak {
                    StreakCallout(banner: streak)
                        .id(streak.id)
                        .transition(.asymmetric(insertion: .scale(scale: 1.6).combined(with: .opacity), removal: .opacity))
                }
                DamageFeedView(hud: hud)
                    .offset(x: 90, y: 24)
                VStack(spacing: 0) {
                    HStack(alignment: .top) {
                        if settings.showRadar && session.config.mode != .aimLab {
                            VStack(alignment: .leading, spacing: 6) {
                                RadarView(map: session.radar, hud: hud, size: compact ? 110 : 150)
                                ZoneLabel(hud: hud)
                            }
                        }
                        Spacer()
                        if session.isEditing {
                            Label(session.editor.map?.name ?? "", systemImage: "hammer.fill")
                                .font(.system(.headline, design: .rounded, weight: .heavy))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 12).padding(.vertical, 6)
                                .background(.black.opacity(HUDPlate.alpha(0.5)), in: PixelCornerShape(step: 3))
                        } else if session.config.mode.hasBots { MatchTopBar(session: session) } else { TopCenter(session: session) }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 6) {
                            if settings.showFPS { FPSLabel(hud: hud) }
                            if settings.showKillFeed { KillFeedView(hud: hud) }
                        }
                        .frame(minWidth: compact ? 110 : 150, alignment: .trailing)
                    }
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 8) {
                            if let status = hud.missionStatus { MissionPanel(status: status) }
                            if let menu = hud.radioMenu { RadioMenuView(menu: menu) }
                        }
                        Spacer()
                    }
                    .padding(.top, 8)
                    .animation(.spring(response: 0.3), value: hud.radioMenu)
                    Spacer()
                    if let banner = hud.roundBanner { RoundBannerView(banner: banner).padding(.bottom, 30) }
                    if let name = hud.spectating { SpectatorLabel(name: name).padding(.bottom, 10) }
                    if let info = hud.killCam { KillCamPanel(info: info).padding(.bottom, 10) }
                    ActionProgressView(hud: hud).padding(.bottom, 10)
                    if let key = hud.guideKey { GuideLabel(key: key).padding(.bottom, 8) }
                    HintLabel(hud: hud)
                        .padding(.bottom, 10)
                    HStack(alignment: .bottom) {
                        VStack(alignment: .leading, spacing: 6) {
                            ChatView(hud: hud)
                            MoneyPopupsView(hud: hud)
                        }
                        Spacer()
                    }
                    .padding(.bottom, 6)
                    if let editor = hud.editor {
                        EditorPanel(status: editor)
                    } else {
                        HStack(alignment: .bottom) {
                            VitalsView(hud: hud, compact: compact)
                            Spacer()
                            SlotBar(hud: hud)
                                .padding(.bottom, 2)
                            Spacer()
                            AmmoView(hud: hud, compact: compact)
                        }
                    }
                }
                .padding(.horizontal, compact ? 64 : 24)
                .padding(.vertical, compact ? 10 : 20)
                .frame(width: canvas.width, height: canvas.height)
                .scaleEffect(scale)
                .frame(width: proxy.size.width, height: proxy.size.height)
                .opacity(settings.highContrastHUD ? 1 : settings.hudOpacity)
                if hud.spectating == nil { DeathOverlay(hud: hud) }
                if hud.showScoreboard && session.config.mode.hasBots { ScoreboardView(hud: hud) }
                PointerHint(hud: hud)
                if session.config.mode == .aimLab { AimLabOverlay(hud: hud) }
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: hud.roundBanner)
        .animation(.spring(response: 0.3, dampingFraction: 0.62), value: hud.streak)
        .allowsHitTesting(false)
        .environment(\.colorScheme, .dark)
    }
}

// MARK: - Pieces

private struct EffectOverlays: View {
    let hud: HUDModel

    var body: some View {
        ZStack {
            // A soft darkening of the corners that draws the eye to the centre.
            if !hud.nightVision && !hud.scoped {
                RadialGradient(colors: [.clear, .clear, .black.opacity(0.3)], center: .center, startRadius: 0, endRadius: 820)
                    .ignoresSafeArea()
            }
            if hud.lowHealth { LowHealthPulse() }
            if hud.nightVision {
                RadialGradient(colors: [.clear, .black.opacity(0.55)], center: .center, startRadius: 120, endRadius: 700)
                    .ignoresSafeArea()
            }
            if hud.damageFlash > 0 {
                RadialGradient(colors: [.clear, Palette.danger.opacity(0.55 * hud.damageFlash)], center: .center, startRadius: 160, endRadius: 650)
                    .ignoresSafeArea()
            }
            if let angle = hud.damageAngle {
                DamageIndicator(angle: angle)
            }
            if !hud.soundCues.isEmpty {
                SoundCueRing(cues: hud.soundCues)
            }
            if hud.flash > 0 {
                Color.white.opacity(hud.flash).ignoresSafeArea()
            }
        }
    }
}

/// Red screen edges that beat like a heart while health is low; steady when flashes are reduced.
private struct LowHealthPulse: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: settings.reduceFlashes)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let beat = settings.reduceFlashes ? 0.5 : pow(max(0, sin(t * 7.5)), 6)
            RadialGradient(colors: [.clear, Palette.danger.opacity(0.18 + 0.22 * beat)], center: .center, startRadius: 220, endRadius: 720)
                .ignoresSafeArea()
        }
        .accessibilityHidden(true)
    }
}

/// "Double kill", "Triple kill", "Ace": a punchy call-out above the crosshair.
private struct StreakCallout: View {
    let banner: StreakBanner

    var body: some View {
        VStack(spacing: 2) {
            Text(LocalizedStringKey(banner.key))
                .font(.system(size: banner.key == "streak.ace" ? 40 : 30, weight: .black, design: .rounded))
                .textCase(.uppercase)
                .tracking(3)
                .foregroundStyle(banner.key == "streak.ace" ? AnyShapeStyle(Palette.accentGradient) : AnyShapeStyle(Color.white))
                .shadow(color: Palette.amber.opacity(0.8), radius: 12)
                .shadow(color: .black, radius: 2)
            if banner.headshot {
                Label("hud.headshot", systemImage: "scope")
                    .font(.system(size: 12, weight: .heavy, design: .rounded))
                    .textCase(.uppercase)
                    .foregroundStyle(Palette.danger)
                    .shadow(color: .black, radius: 2)
            }
        }
        .offset(y: -130)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }
}

private struct DamageIndicator: View {
    let angle: Double

    var body: some View {
        Canvas { context, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let r = min(size.width, size.height) * 0.28
            var p = Path()
            p.addArc(center: c, radius: r, startAngle: .radians(angle - .pi / 2 - 0.35), endAngle: .radians(angle - .pi / 2 + 0.35), clockwise: false)
            context.stroke(p, with: .color(Palette.danger.opacity(0.85)), style: StrokeStyle(lineWidth: 10, lineCap: .butt))
        }
        .ignoresSafeArea()
    }
}

/// Enemy sounds around the crosshair: footprints for steps, a burst for shots, a flame for explosions.
private struct SoundCueRing: View {
    let cues: [SoundCue]

    var body: some View {
        GeometryReader { proxy in
            let c = CGPoint(x: proxy.size.width / 2, y: proxy.size.height / 2)
            let r = min(proxy.size.width, proxy.size.height) * 0.2
            ForEach(cues) { cue in
                Image(systemName: symbol(cue.kind))
                    .font(.system(size: cue.kind == .step ? 15 : 19, weight: .heavy))
                    .foregroundStyle(color(cue.kind))
                    .padding(5)
                    .background(.black.opacity(0.45), in: Circle())
                    .opacity(0.35 + 0.65 * cue.strength)
                    .position(x: c.x + CGFloat(sin(cue.angle)) * r, y: c.y - CGFloat(cos(cue.angle)) * r)
            }
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private func symbol(_ kind: SoundCue.Kind) -> String {
        switch kind {
        case .step: "shoeprints.fill"
        case .shot: "burst.fill"
        case .blast: "flame.fill"
        }
    }

    private func color(_ kind: SoundCue.Kind) -> Color {
        switch kind {
        case .step: .white
        case .shot: Palette.amber
        case .blast: Palette.danger
        }
    }
}

private struct ScopeOverlay: View {
    var body: some View {
        GeometryReader { proxy in
            let s = min(proxy.size.width, proxy.size.height) * 0.96
            ZStack {
                Rectangle().fill(.black)
                    .mask {
                        Rectangle()
                            .overlay(Circle().frame(width: s, height: s).blendMode(.destinationOut))
                            .compositingGroup()
                    }
                Rectangle().fill(.black).frame(width: proxy.size.width, height: 1.5)
                Rectangle().fill(.black).frame(width: 1.5, height: proxy.size.height)
                Circle().stroke(.black, lineWidth: 6).frame(width: s, height: s)
            }
        }
        .ignoresSafeArea()
    }
}

private struct CrosshairLayer: View {
    let hud: HUDModel

    var body: some View {
        // Centred on the whole screen, safe areas included: that is where the camera points.
        GeometryReader { proxy in
            CrosshairView(spread: hud.spread, halfHeight: proxy.size.height / 2, hitMarker: hud.hitMarker,
                          headshotMarker: hud.headshotMarker, killMarker: hud.killMarker, dark: hud.aimOnBright)
                .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
        .ignoresSafeArea()
    }
}

private struct DamageFeedView: View {
    let hud: HUDModel

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(hud.damageFeed) { entry in
                HStack(spacing: 6) {
                    Text(verbatim: "-\(entry.amount)")
                        .font(.system(size: entry.headshot ? 20 : 16, weight: .heavy, design: .rounded))
                        .foregroundStyle(entry.headshot ? Palette.danger : .white)
                    Text(LocalizedStringKey(entry.zoneKey))
                        .font(.system(size: 11, weight: .bold, design: .rounded))
                        .textCase(.uppercase)
                        .foregroundStyle(.white.opacity(0.7))
                }
                .shadow(color: .black, radius: 2)
                .transition(.asymmetric(insertion: .scale(scale: 1.4).combined(with: .opacity), removal: .opacity))
            }
        }
        .animation(.spring(response: 0.25, dampingFraction: 0.6), value: hud.damageFeed)
        .frame(width: 140, alignment: .leading)
    }
}

private struct ZoneLabel: View {
    let hud: HUDModel

    var body: some View {
        if !hud.zoneKey.isEmpty {
            Text(LocalizedStringKey(hud.zoneKey))
                .font(.system(.caption, design: .rounded, weight: .heavy))
                .textCase(.uppercase)
                .tracking(1.2)
                .foregroundStyle(Palette.gold)
                .shadow(color: .black, radius: 2)
                .contentTransition(.opacity)
                .animation(.easeInOut, value: hud.zoneKey)
        }
    }
}

private struct FPSLabel: View {
    let hud: HUDModel

    var body: some View {
        Text(verbatim: "\(hud.fps) FPS")
            .font(.system(.caption, design: .monospaced, weight: .bold))
            .foregroundStyle(hud.fps >= 55 ? Palette.health : Palette.gold)
            .padding(.horizontal, 6).padding(.vertical, 2)
            .background(.black.opacity(HUDPlate.alpha(0.4)), in: PixelCornerShape(step: 2))
    }
}

private struct TopCenter: View {
    let session: GameSession

    var body: some View {
        let hud = session.hud
        VStack(spacing: 4) {
            Text(session.config.mode.titleKey)
                .font(.system(.caption2, design: .rounded, weight: .heavy))
                .textCase(.uppercase)
                .tracking(2)
                .foregroundStyle(.white.opacity(0.7))
            HStack(spacing: 10) {
                Image(systemName: session.config.mode == .aimLab ? "timer" : "clock")
                Text(verbatim: hud.timerText)
                    .font(.system(.title3, design: .monospaced, weight: .heavy))
                    .contentTransition(.numericText())
            }
            .foregroundStyle(session.config.mode == .aimLab && hud.aimTimeLeft <= 10 ? Palette.danger : .white)
            .padding(.horizontal, 14).padding(.vertical, 5)
            .background(.black.opacity(0.45), in: PixelCornerShape(step: 3))
            if session.config.mode == .aimLab {
                HStack(spacing: 14) {
                    Label { Text(verbatim: "\(hud.aimScore)") } icon: { Image(systemName: "star.fill").foregroundStyle(Palette.gold) }
                    Label { Text(verbatim: "\(hud.aimShots > 0 ? hud.aimHits * 100 / hud.aimShots : 0)%") } icon: { Image(systemName: "scope") }
                }
                .font(.system(.callout, design: .rounded, weight: .heavy))
                .foregroundStyle(.white)
                .shadow(color: .black, radius: 2)
            }
        }
    }
}

private struct KillFeedView: View {
    let hud: HUDModel

    var body: some View {
        VStack(alignment: .trailing, spacing: 4) {
            ForEach(hud.killFeed) { entry in
                HStack(spacing: 6) {
                    if !entry.killer.isEmpty {
                        Text(verbatim: entry.killer).foregroundStyle(Palette.gold)
                    }
                    WeaponIconView(id: entry.weapon, tint: .white)
                        .frame(width: 40, height: 14)
                    if entry.wallbang { Image(systemName: "square.stack.3d.up.fill").font(.caption2) }
                    if entry.headshot { Image(systemName: "scope").font(.caption2).foregroundStyle(Palette.danger) }
                    Text(verbatim: entry.victim).foregroundStyle(entry.playerKill ? Palette.terrorist : Palette.danger)
                }
                .font(.system(.caption, design: .rounded, weight: .bold))
                .padding(.horizontal, 8).padding(.vertical, 4)
                .background(.black.opacity(HUDPlate.alpha(0.5)), in: PixelCornerShape(step: 2))
                .overlay(PixelCornerShape(step: 2).strokeBorder(entry.playerKill ? Palette.danger.opacity(0.8) : .clear, lineWidth: 1))
                .transition(.move(edge: .trailing).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.8), value: hud.killFeed)
    }
}

/// Who took the player down, shown while the camera turns to them.
private struct KillCamPanel: View {
    let info: KillCamInfo

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 8) {
                Text(verbatim: L10n.format("hud.killedBy", info.name))
                    .font(.system(.headline, design: .rounded, weight: .heavy))
                if info.headshot { Image(systemName: "scope").foregroundStyle(Palette.danger) }
            }
            HStack(spacing: 12) {
                WeaponIconView(id: info.weapon, tint: .white).frame(width: 52, height: 18)
                Text(verbatim: info.weapon.spec.displayName)
                Text(verbatim: L10n.format("hud.killerHealth", info.health)).foregroundStyle(Palette.health)
                Text(verbatim: L10n.format("hud.distance", info.distance)).foregroundStyle(.white.opacity(0.75))
            }
            .font(.system(.caption, design: .rounded, weight: .bold))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16).padding(.vertical, 9)
        .background(.black.opacity(HUDPlate.alpha(0.6)), in: PixelCornerShape(step: 3))
        .overlay(PixelCornerShape(step: 3).strokeBorder(Palette.danger.opacity(0.7), lineWidth: 1))
        .transition(.opacity)
        .accessibilityElement(children: .combine)
    }
}

/// A one-time tip for new players.
private struct GuideLabel: View {
    let key: String

    var body: some View {
        Label(LocalizedStringKey(key), systemImage: "lightbulb.fill")
            .font(.system(.callout, design: .rounded, weight: .bold))
            .foregroundStyle(.white)
            .labelStyle(.titleAndIcon)
            .padding(.horizontal, 14).padding(.vertical, 8)
            .background(Palette.amber.opacity(0.55), in: PixelCornerShape(step: 3))
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .id(key)
    }
}

private struct HintLabel: View {
    let hud: HUDModel

    var body: some View {
        if let hint = hud.hint {
            Text(verbatim: hint)
                .font(.system(.callout, design: .rounded, weight: .bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(.black.opacity(HUDPlate.alpha(0.5)), in: PixelCornerShape(step: 3))
        }
    }
}

private struct VitalsView: View {
    let hud: HUDModel
    let compact: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "dollarsign.square.fill").foregroundStyle(Palette.health)
                Text(verbatim: hud.infiniteMoney ? "∞" : "$\(hud.money)")
                    .font(.system(.headline, design: .monospaced, weight: .heavy))
                    .foregroundStyle(Palette.health)
            }
            .shadow(color: .black, radius: 2)
            HStack(spacing: compact ? 10 : 16) {
                VitalBlock(symbol: "cross.fill", value: hud.health, color: hud.health <= 25 ? Palette.danger : .white, bar: Palette.health, compact: compact)
                VitalBlock(symbol: hud.helmet ? "shield.lefthalf.filled" : "shield.fill", value: hud.armor, color: .white, bar: Palette.armor, compact: compact)
            }
        }
    }
}

private struct VitalBlock: View {
    let symbol: String
    let value: Int
    let color: Color
    let bar: Color
    let compact: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Image(systemName: symbol).font(compact ? .callout : .title3).foregroundStyle(bar)
                Text(verbatim: "\(value)")
                    .font(.system(size: compact ? 24 : 32, weight: .heavy, design: .rounded))
                    .foregroundStyle(color)
                    .contentTransition(.numericText(value: Double(value)))
                    .animation(.snappy, value: value)
            }
            HStack(spacing: 2) {
                ForEach(0..<10, id: \.self) { i in
                    Rectangle()
                        .fill(i < (value + 9) / 10 ? bar : Color.white.opacity(0.15))
                        .frame(width: compact ? 6 : 8, height: 5)
                }
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(.black.opacity(0.42), in: PixelCornerShape(step: 3))
    }
}

private struct SlotBar: View {
    let hud: HUDModel

    var body: some View {
        HStack(spacing: 6) {
            ForEach(hud.slots) { slot in
                VStack(spacing: 2) {
                    WeaponIconView(id: slot.weapon, tint: slot.selected ? Palette.gold : .white.opacity(0.6))
                        .frame(width: slot.slot == 4 ? 16 : 46, height: 16)
                    Text(verbatim: slot.count > 1 ? "\(slot.slot)×\(slot.count)" : "\(slot.slot)")
                        .font(.system(size: 9, weight: .heavy, design: .monospaced))
                        .foregroundStyle(slot.selected ? Palette.gold : .white.opacity(0.6))
                }
                .padding(.horizontal, 6).padding(.vertical, 4)
                .background(.black.opacity(slot.selected ? 0.55 : 0.3), in: PixelCornerShape(step: 2))
                .scaleEffect(slot.selected ? 1.08 : 1)
                .animation(.spring(response: 0.25), value: slot.selected)
            }
        }
    }
}

private struct AmmoView: View {
    let hud: HUDModel
    let compact: Bool

    var body: some View {
        let spec = hud.weapon.spec
        VStack(alignment: .trailing, spacing: 4) {
            HStack(spacing: 8) {
                WeaponIconView(id: hud.weapon, tint: .white)
                    .frame(width: compact ? 70 : 96, height: compact ? 22 : 28)
                Text(verbatim: spec.displayName)
                    .font(.system(.caption, design: .rounded, weight: .heavy))
                    .textCase(.uppercase)
                    .foregroundStyle(.white.opacity(0.75))
            }
            if spec.category != .knife {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(verbatim: "\(hud.clip)")
                        .font(.system(size: compact ? 30 : 40, weight: .heavy, design: .rounded))
                        .foregroundStyle(hud.clip == 0 ? Palette.danger : (spec.magazine > 0 && hud.clip <= spec.magazine / 4 ? Palette.gold : .white))
                        .contentTransition(.numericText(value: Double(hud.clip)))
                        .animation(.snappy(duration: 0.15), value: hud.clip)
                    if spec.category != .grenade {
                        Text(verbatim: "/ \(hud.reserve)")
                            .font(.system(size: compact ? 15 : 18, weight: .bold, design: .rounded))
                            .foregroundStyle(.white.opacity(0.6))
                    }
                }
            }
            if hud.reloading {
                GeometryReader { g in
                    ZStack(alignment: .leading) {
                        Rectangle().fill(.white.opacity(0.15))
                        Rectangle().fill(Palette.gold).frame(width: g.size.width * hud.reloadProgress)
                    }
                }
                .frame(width: 110, height: 5)
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 8)
        .background(.black.opacity(0.42), in: PixelCornerShape(step: 3))
        .shadow(color: .black.opacity(0.3), radius: 4)
    }
}

private struct DeathOverlay: View {
    let hud: HUDModel

    var body: some View {
        if hud.dead {
            VStack(spacing: 8) {
                Text("hud.dead")
                    .font(.system(size: 34, weight: .heavy, design: .rounded))
                    .textCase(.uppercase)
                    .foregroundStyle(Palette.danger)
                if hud.respawnIn >= 0 {
                    Text(String(format: L10n.string("hud.respawn"), hud.respawnIn))
                        .font(.system(.callout, design: .rounded, weight: .bold))
                        .foregroundStyle(.white)
                }
            }
            .shadow(color: .black, radius: 4)
            .transition(.scale.combined(with: .opacity))
        }
    }
}

private struct PointerHint: View {
    let hud: HUDModel

    var body: some View {
        #if os(macOS)
        if !hud.captured && !hud.paused && !hud.buyOpen && !hud.loading && hud.aimResult == nil {
            Label("hud.clickToPlay", systemImage: "cursorarrow.click.2")
                .font(.system(.title3, design: .rounded, weight: .heavy))
                .foregroundStyle(.white)
                .padding(.horizontal, 18).padding(.vertical, 10)
                .background(.black.opacity(0.6), in: PixelCornerShape(step: 4))
        }
        #endif
    }
}

private struct AimLabOverlay: View {
    let hud: HUDModel

    var body: some View {
        if hud.aimCountdown > 0 {
            Text(verbatim: "\(hud.aimCountdown)")
                .font(.system(size: 120, weight: .heavy, design: .rounded))
                .foregroundStyle(Palette.gold)
                .shadow(color: .black.opacity(0.6), radius: 8)
                .contentTransition(.numericText(countsDown: true))
                .animation(.spring, value: hud.aimCountdown)
        }
    }
}

/// The map editor's tool, what is placed so far and the controls.
private struct EditorPanel: View {
    let status: EditorStatus

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                Rectangle()
                    .fill(Color(red: Double(status.color.x), green: Double(status.color.y), blue: Double(status.color.z)))
                    .frame(width: 26, height: 26)
                    .overlay(Rectangle().strokeBorder(.white.opacity(0.7), lineWidth: 2))
                Text(LocalizedStringKey(status.toolKey)).font(.system(.headline, design: .rounded, weight: .heavy))
                Text(verbatim: "\(status.index)/\(status.count)").font(.caption.monospacedDigit()).foregroundStyle(.white.opacity(0.6))
                Divider().frame(height: 20)
                // Numbers only: verbatim, so they do not become keys in the string catalog.
                Label { Text(verbatim: "\(status.spawnsT)") } icon: { Image(systemName: "flame.fill") }.foregroundStyle(Palette.terrorist)
                Label { Text(verbatim: "\(status.spawnsCT)") } icon: { Image(systemName: "shield.fill") }.foregroundStyle(Palette.counterTerrorist)
                Label { Text(verbatim: "\(status.sites)/2") } icon: { Image(systemName: "scope") }.foregroundStyle(Palette.gold)
                if status.boxCorner { Label("editor.box", systemImage: "cube.transparent").foregroundStyle(Palette.amber) }
                Image(systemName: status.saved ? "checkmark.circle" : "pencil.circle")
                    .foregroundStyle(status.saved ? Palette.success : .white.opacity(0.7))
            }
            Text("editor.controls")
                .font(.caption)
                .foregroundStyle(.white.opacity(0.75))
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14).padding(.vertical, 10)
        .background(.black.opacity(HUDPlate.alpha(0.55)), in: PixelCornerShape(step: 3))
        .accessibilityElement(children: .combine)
    }
}
