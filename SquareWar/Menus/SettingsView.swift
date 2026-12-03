//
//  SettingsView.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI
import UniformTypeIdentifiers

enum SettingsTab: String, CaseIterable, Identifiable {
    case general, controls, graphics, audio, game, about
    var id: String { rawValue }
    var titleKey: LocalizedStringKey { LocalizedStringKey("settings.tab.\(rawValue)") }
    var symbol: String {
        switch self {
        case .general: "globe"
        case .controls: "gamecontroller.fill"
        case .graphics: "sparkles.tv.fill"
        case .audio: "speaker.wave.2.fill"
        case .game: "flag.checkered"
        case .about: "info.circle.fill"
        }
    }
}

/// Every preference, reachable from the main menu and the pause menu.
struct SettingsView: View {
    var inGame = false
    @Environment(AppSettings.self) private var settings
    @Environment(AppRouter.self) private var router
    @State private var tab: SettingsTab = .general
    @State private var editingTouchLayout = false
    @State private var tipsReset = false
    @State private var confirmErase = false
    @State private var erased = false
    @State private var exporting = false
    @State private var exportDocument: BackupDocument?
    @State private var importing = false
    @State private var pendingRestore: Backup?
    @State private var backupMessage: LocalizedStringKey?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            tabBar
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    switch tab {
                    case .general: general
                    case .controls: controls
                    case .graphics: graphics
                    case .audio: audio
                    case .game: game
                    case .about: about
                    }
                }
                .padding(.vertical, 4)
            }
            .scrollIndicators(.hidden)
        }
    }

    private var tabBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(SettingsTab.allCases.filter { !(inGame && $0 == .about) }) { t in
                    Button {
                        AudioEngine.shared.play(.uiHover)
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) { tab = t }
                    } label: {
                        Label(t.titleKey, systemImage: t.symbol)
                            .font(.system(.caption, design: .rounded, weight: .bold))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .foregroundStyle(tab == t ? Palette.ink : .primary)
                            .background(tab == t ? AnyShapeStyle(Palette.accentGradient) : AnyShapeStyle(Color.primary.opacity(0.06)), in: PixelCornerShape(step: 3))
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(tab == t ? .isSelected : [])
                }
            }
        }
    }

    // MARK: Tabs

    @ViewBuilder private var general: some View {
        @Bindable var s = settings
        SettingCard(title: "settings.language") {
            Picker("settings.language", selection: $s.language) {
                ForEach(AppLanguage.allCases) { Text(verbatim: $0.nativeName).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
        SettingCard(title: "settings.appearance") {
            Picker("settings.appearance", selection: $s.appearance) {
                ForEach(Appearance.allCases) { Text($0.titleKey).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
        }
        if !inGame {
            SettingCard(title: "settings.data") {
                Text("settings.data.local").font(.callout).foregroundStyle(.secondary)
                ToggleRow(title: "settings.iCloudSync", isOn: Bindable(settings).iCloudSync)
                HStack(spacing: 8) {
                    Button {
                        AudioEngine.shared.play(.uiClick)
                        exportDocument = BackupDocument(data: (try? Backup.encode(.current)) ?? Data())
                        exporting = true
                    } label: {
                        Label("settings.data.export", systemImage: "square.and.arrow.up").frame(maxWidth: .infinity)
                    }
                    Button {
                        AudioEngine.shared.play(.uiClick)
                        importing = true
                    } label: {
                        Label("settings.data.import", systemImage: "square.and.arrow.down").frame(maxWidth: .infinity)
                    }
                }
                .buttonStyle(VoxelButtonStyle(kind: .secondary, compact: true))
                if let backupMessage {
                    Text(backupMessage).font(.caption).foregroundStyle(.secondary)
                }
                Button(role: .destructive) {
                    AudioEngine.shared.play(.uiClick)
                    confirmErase = true
                } label: {
                    Label(erased ? "settings.data.erased" : "settings.data.erase", systemImage: erased ? "checkmark" : "trash.fill")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(VoxelButtonStyle(kind: .destructive, compact: true))
                .disabled(erased)
                .confirmationDialog("settings.data.erase.confirm", isPresented: $confirmErase, titleVisibility: .visible) {
                    Button("settings.data.erase", role: .destructive) {
                        StatsStore.shared.erase()
                        Progression.shared.erase()
                        GuideStore.reset()
                        erased = true
                    }
                } message: {
                    Text("settings.data.erase.detail")
                }
                .fileExporter(isPresented: $exporting, document: exportDocument, contentType: .json,
                              defaultFilename: "Square War Backup") { result in
                    if case .success = result { backupMessage = "settings.data.exported" }
                }
                .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) { result in
                    guard case .success(let url) = result else { return }
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    if let data = try? Data(contentsOf: url), let backup = try? Backup.decode(data) {
                        pendingRestore = backup
                    } else {
                        backupMessage = "settings.data.importFailed"
                    }
                }
                .confirmationDialog("settings.data.import.confirm", isPresented: Binding(get: { pendingRestore != nil }, set: { if !$0 { pendingRestore = nil } }),
                                    titleVisibility: .visible) {
                    Button("settings.data.import") {
                        pendingRestore?.restore()
                        pendingRestore = nil
                        backupMessage = "settings.data.imported"
                    }
                } message: {
                    if let backup = pendingRestore {
                        Text(String(format: L10n.string("settings.data.import.detail"),
                                    Progression.level(forXP: backup.progress.xp).level,
                                    backup.exportedAt.formatted(date: .abbreviated, time: .shortened)))
                    }
                }
            }
        }
    }

    @ViewBuilder private var controls: some View {
        @Bindable var s = settings
        SettingCard(title: "settings.controls.aim") {
            SliderRow(title: "settings.sensitivity", value: $s.mouseSensitivity, range: 0.1...10, step: 0.1) { String(format: "%.1f", $0) }
            SliderRow(title: "settings.zoomSensitivity", value: $s.zoomSensitivity, range: 0.2...2, step: 0.05) { String(format: "%.2f", $0) }
            ToggleRow(title: "settings.invertY", isOn: $s.invertY)
        }
        SettingCard(title: "settings.controls.controller") {
            SliderRow(title: "settings.stickSensitivity", value: $s.stickSensitivity, range: 0.4...2.5, step: 0.05) { String(format: "%.2f", $0) }
            ToggleRow(title: "settings.aimAssist", isOn: $s.aimAssist)
            Text("settings.aimAssist.detail").font(.caption).foregroundStyle(.secondary)
            SliderRow(title: "settings.stickDeadZone", value: $s.stickDeadZone, range: 0.02...0.4, step: 0.01) { "\(Int(($0 * 100).rounded()))%" }
        }
        #if os(iOS)
        SettingCard(title: "settings.controls.touch") {
            SliderRow(title: "settings.touchSize", value: $s.touchControlScale, range: 0.7...1.4, step: 0.05) { "\(Int($0 * 100))%" }
            SliderRow(title: "settings.touchOpacity", value: $s.touchControlOpacity, range: 0.2...1, step: 0.05) { "\(Int($0 * 100))%" }
            ToggleRow(title: "settings.gyro", isOn: $s.gyroAim)
            if settings.gyroAim {
                SliderRow(title: "settings.gyroSensitivity", value: $s.gyroSensitivity, range: 0.2...3, step: 0.1) { String(format: "%.1f", $0) }
            }
            ToggleRow(title: "settings.leftHanded", isOn: $s.leftHanded)
            ToggleRow(title: "settings.autoFire", isOn: $s.autoFire)
            ToggleRow(title: "settings.haptics", isOn: $s.haptics)
            Button {
                editingTouchLayout = true
            } label: {
                Label("settings.touchLayout", systemImage: "hand.draw.fill").frame(maxWidth: .infinity)
            }
            .buttonStyle(VoxelButtonStyle(kind: .secondary, compact: true))
        }
        .fullScreenCover(isPresented: $editingTouchLayout) { TouchLayoutEditor() }
        #endif
        SettingCard(title: "settings.controls.keys") {
            BindingsList()
        }
        Button("settings.reset") { settings.resetControls() }
            .buttonStyle(VoxelButtonStyle(kind: .secondary, compact: true))
    }

    @ViewBuilder private var graphics: some View {
        @Bindable var s = settings
        SettingCard(title: "settings.graphics.display") {
            HStack(spacing: 6) {
                ForEach(GraphicsPreset.allCases) { preset in
                    Button {
                        AudioEngine.shared.play(.uiClick)
                        settings.apply(preset)
                    } label: {
                        Text(preset.titleKey).frame(maxWidth: .infinity)
                    }
                    .buttonStyle(VoxelButtonStyle(kind: settings.graphicsPreset == preset ? .primary : .secondary, compact: true))
                }
            }
            SliderRow(title: "settings.fov", value: $s.fieldOfView, range: 70...110, step: 1) { "\(Int($0))°" }
            SliderRow(title: "settings.viewDistance", value: $s.viewDistance, range: 48...220, step: 4) { "\(Int($0))" }
            HStack {
                Text("settings.fpsLimit").font(.callout)
                Spacer()
                Picker("settings.fpsLimit", selection: $s.fpsLimit) {
                    Text(verbatim: "30").tag(30)
                    Text(verbatim: "60").tag(60)
                    Text(verbatim: "90").tag(90)
                    Text(verbatim: "120").tag(120)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: 200)
            }
            HStack {
                Text("settings.particles").font(.callout)
                Spacer()
                Picker("settings.particles", selection: $s.particleQuality) {
                    ForEach(ParticleQuality.allCases) { Text($0.titleKey).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(maxWidth: 260)
            }
            ToggleRow(title: "settings.shadows", isOn: $s.shadows)
            ToggleRow(title: "settings.showFPS", isOn: $s.showFPS)
        }
        SettingCard(title: "settings.batterySaver") {
            ToggleRow(title: "settings.batterySaver.toggle", isOn: $s.batterySaver)
            Text("settings.batterySaver.detail").font(.caption).foregroundStyle(.secondary)
        }
        SettingCard(title: "settings.crosshair") {
            HStack(alignment: .center, spacing: 16) {
                ZStack {
                    LinearGradient(colors: [Color(red: 0.55, green: 0.7, blue: 0.9), Color(red: 0.86, green: 0.74, blue: 0.52)], startPoint: .top, endPoint: .bottom)
                    CrosshairView()
                }
                .frame(width: 110, height: 110)
                .clipShape(PixelCornerShape(step: 4))
                VStack(alignment: .leading, spacing: 8) {
                    Picker("settings.crosshair.color", selection: $s.crosshairColor) {
                        ForEach(CrosshairColor.allCases) { c in
                            let need = Progression.crosshairUnlockLevel(c)
                            if need <= Progression.shared.level || c == s.crosshairColor {
                                Text(c.titleKey).tag(c)
                            } else {
                                Text("\(Text(c.titleKey)) · \(Text(String(format: L10n.string("profile.unlockAt"), need)))").tag(c)
                                    .selectionDisabled(true)
                            }
                        }
                    }
                    ToggleRow(title: "settings.crosshair.dot", isOn: $s.crosshairDot)
                    ToggleRow(title: "settings.crosshair.adaptive", isOn: $s.adaptiveCrosshair)
                    ToggleRow(title: "settings.crosshair.dynamic", isOn: $s.crosshairDynamic)
                }
            }
            SliderRow(title: "settings.crosshair.size", value: $s.crosshairSize, range: 3...18, step: 1) { "\(Int($0))" }
            SliderRow(title: "settings.crosshair.thickness", value: $s.crosshairThickness, range: 1...5, step: 0.5) { String(format: "%.1f", $0) }
            SliderRow(title: "settings.crosshair.gap", value: $s.crosshairGap, range: 0...12, step: 1) { "\(Int($0))" }
            SliderRow(title: "settings.crosshair.opacity", value: $s.crosshairOpacity, range: 0.2...1, step: 0.05) { "\(Int($0 * 100))%" }
            Button("settings.reset") { settings.resetCrosshair() }
                .buttonStyle(VoxelButtonStyle(kind: .secondary, compact: true))
        }
    }

    @ViewBuilder private var audio: some View {
        @Bindable var s = settings
        SettingCard(title: "settings.tab.audio") {
            SliderRow(title: "settings.volume.master", value: $s.masterVolume, range: 0...1, step: 0.05) { "\(Int($0 * 100))%" }
            SliderRow(title: "settings.volume.effects", value: $s.effectsVolume, range: 0...1, step: 0.05) { "\(Int($0 * 100))%" }
            SliderRow(title: "settings.volume.music", value: $s.musicVolume, range: 0...1, step: 0.05) { "\(Int($0 * 100))%" }
            ToggleRow(title: "settings.matchMusic", isOn: $s.matchMusic)
            SliderRow(title: "settings.volume.voice", value: $s.voiceVolume, range: 0...1, step: 0.05) { "\(Int($0 * 100))%" }
        }
        SettingCard(title: "settings.volume.mix") {
            SliderRow(title: "settings.volume.weapons", value: $s.weaponsVolume, range: 0...1, step: 0.05) { "\(Int($0 * 100))%" }
            SliderRow(title: "settings.volume.footsteps", value: $s.footstepsVolume, range: 0...1, step: 0.05) { "\(Int($0 * 100))%" }
            SliderRow(title: "settings.volume.world", value: $s.worldVolume, range: 0...1, step: 0.05) { "\(Int($0 * 100))%" }
            SliderRow(title: "settings.volume.interface", value: $s.interfaceVolume, range: 0...1, step: 0.05) { "\(Int($0 * 100))%" }
        }
    }

    @ViewBuilder private var game: some View {
        @Bindable var s = settings
        SettingCard(title: "settings.game.hud") {
            SliderRow(title: "settings.hudScale", value: $s.hudScale, range: 0.8...1.25, step: 0.05) { "\(Int(($0 * 100).rounded()))%" }
            SliderRow(title: "settings.hudOpacity", value: $s.hudOpacity, range: 0.4...1, step: 0.05) { "\(Int(($0 * 100).rounded()))%" }
            ToggleRow(title: "settings.showDamage", isOn: $s.showDamage)
            ToggleRow(title: "settings.hitMarker", isOn: $s.showHitMarker)
            ToggleRow(title: "settings.compass", isOn: $s.showCompass)
            ToggleRow(title: "settings.killFeed", isOn: $s.showKillFeed)
            ToggleRow(title: "settings.radar", isOn: $s.showRadar)
            ToggleRow(title: "settings.trajectory", isOn: $s.grenadeTrajectory)
            ToggleRow(title: "settings.weather", isOn: $s.weatherEffects)
            Button {
                AudioEngine.shared.play(.uiClick)
                GuideStore.reset()
                tipsReset = true
            } label: {
                Label(tipsReset ? "settings.tipsReset.done" : "settings.tipsReset", systemImage: tipsReset ? "checkmark" : "lightbulb.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(VoxelButtonStyle(kind: .secondary, compact: true))
            .disabled(tipsReset)
        }
        SettingCard(title: "settings.game.match") {
            ToggleRow(title: "settings.friendlyFire", isOn: $s.friendlyFire)
            Text("settings.friendlyFire.detail").font(.caption).foregroundStyle(.secondary)
        }
        SettingCard(title: "settings.game.accessibility") {
            ToggleRow(title: "settings.reduceFlashes", isOn: $s.reduceFlashes)
            ToggleRow(title: "settings.colorblind", isOn: $s.colorblindTeams)
            ToggleRow(title: "settings.highContrast", isOn: $s.highContrastHUD)
        }
    }

    @ViewBuilder private var about: some View {
        SettingCard(title: "settings.tab.about") {
            HStack {
                Text("about.version").font(.callout)
                Spacer()
                Text(verbatim: "\(AppInfo.version) (\(AppInfo.build))").font(.system(.callout, design: .monospaced))
            }
            CreditsView()
                .frame(maxWidth: .infinity)
                .padding(.vertical, 6)
            Button {
                AudioEngine.shared.play(.uiClick)
                router.replaySplash()
            } label: {
                Label("about.replaySplash", systemImage: "play.rectangle.fill").frame(maxWidth: .infinity)
            }
            .buttonStyle(VoxelButtonStyle(kind: .secondary, compact: true))
        }
    }
}

/// A group of settings inside a soft card.
struct SettingCard<Content: View>: View {
    let title: LocalizedStringKey
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(.system(.caption, design: .rounded, weight: .heavy))
                .textCase(.uppercase)
                .tracking(1.4)
                .foregroundStyle(Palette.amber)
            content
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.primary.opacity(0.045), in: PixelCornerShape(step: 4))
    }
}

struct SliderRow: View {
    let title: LocalizedStringKey
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    let format: (Double) -> String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).font(.callout)
                Spacer()
                Text(verbatim: format(value))
                    .font(.system(.caption, design: .monospaced, weight: .bold))
                    .foregroundStyle(.secondary)
            }
            Slider(value: $value, in: range, step: step)
                .tint(Palette.amber)
                .accessibilityLabel(Text(title))
        }
    }
}

struct ToggleRow: View {
    let title: LocalizedStringKey
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) { Text(title).font(.callout) }
            .tint(Palette.amber)
    }
}

/// Default key bindings, shown in Settings.
enum KeyHelp {
    struct Row { let action: String; let keys: String }
    static let rows: [Row] = [
        Row(action: "keys.move", keys: "W A S D"),
        Row(action: "keys.jump", keys: "Space"),
        Row(action: "keys.crouch", keys: "Ctrl / C"),
        Row(action: "keys.walk", keys: "Shift"),
        Row(action: "keys.fire", keys: "Mouse 1"),
        Row(action: "keys.aim", keys: "Mouse 2"),
        Row(action: "keys.reload", keys: "R"),
        Row(action: "keys.weapons", keys: "1-5 · Wheel"),
        Row(action: "keys.lastWeapon", keys: "Q"),
        Row(action: "keys.drop", keys: "G"),
        Row(action: "keys.inspect", keys: "F"),
        Row(action: "keys.buy", keys: "B"),
        Row(action: "keys.nightVision", keys: "N"),
        Row(action: "keys.pause", keys: "Esc")
    ]
}
