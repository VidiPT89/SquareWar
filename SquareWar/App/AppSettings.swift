//
//  AppSettings.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI
import MediaAccessibility
import Observation

nonisolated enum SettingsKey {
    static let language = "appLanguage"
    static let appearance = "appearance"
}

enum AppLanguage: String, CaseIterable, Identifiable {
    case portuguese = "pt-PT"
    case english = "en"

    var id: String { rawValue }

    var nativeName: String {
        switch self {
        case .portuguese: "Português (PT)"
        case .english: "English"
        }
    }

    /// First launch: Portuguese when the system prefers Portuguese, English otherwise.
    static var systemDefault: AppLanguage {
        let preferred = Locale.preferredLanguages.first ?? "en"
        return preferred.hasPrefix("pt") ? .portuguese : .english
    }
}

enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }

    var titleKey: LocalizedStringKey {
        switch self {
        case .system: "settings.appearance.system"
        case .light: "settings.appearance.light"
        case .dark: "settings.appearance.dark"
        }
    }
}

/// One tap for the graphics settings: view distance, particles and shadows together.
enum GraphicsPreset: String, CaseIterable, Identifiable {
    case low, medium, high, ultra
    var id: String { rawValue }
    var titleKey: LocalizedStringKey { LocalizedStringKey("settings.preset." + rawValue) }
    var viewDistance: Double {
        switch self {
        case .low: 72
        case .medium: 112
        case .high: 160
        case .ultra: 220
        }
    }
    var particles: ParticleQuality {
        switch self {
        case .low: .low
        case .medium: .medium
        case .high, .ultra: .high
        }
    }
    var shadows: Bool { self != .low }
}

extension AppSettings {
    func apply(_ preset: GraphicsPreset) {
        viewDistance = preset.viewDistance
        particleQuality = preset.particles
        shadows = preset.shadows
    }

    /// The preset matching the current values, if any.
    var graphicsPreset: GraphicsPreset? {
        GraphicsPreset.allCases.first { $0.viewDistance == viewDistance && $0.particles == particleQuality && $0.shadows == shadows }
    }
}

enum ParticleQuality: Int, CaseIterable, Identifiable {
    case low, medium, high

    var id: Int { rawValue }

    var titleKey: LocalizedStringKey {
        switch self {
        case .low: "settings.quality.low"
        case .medium: "settings.quality.medium"
        case .high: "settings.quality.high"
        }
    }

    var multiplier: Float {
        switch self {
        case .low: 0.35
        case .medium: 0.7
        case .high: 1
        }
    }
}

enum CrosshairColor: String, CaseIterable, Identifiable {
    case green, yellow, cyan, white, red, magenta

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .green: Color(red: 0.3, green: 1, blue: 0.35)
        case .yellow: Color(red: 1, green: 0.85, blue: 0.1)
        case .cyan: Color(red: 0.2, green: 0.95, blue: 1)
        case .white: .white
        case .red: Color(red: 1, green: 0.25, blue: 0.2)
        case .magenta: Color(red: 1, green: 0.3, blue: 0.9)
        }
    }

    var titleKey: LocalizedStringKey {
        LocalizedStringKey("settings.crosshair.color." + rawValue)
    }
}

/// How well bots react, aim and play as a team.
enum BotDifficulty: String, CaseIterable, Identifiable, Codable {
    case beginner, easy, normal, hard, expert
    var id: String { rawValue }
    var titleKey: String { "difficulty.\(rawValue)" }
    /// Beginner and easy bots: softer reactions to noise and fewer tricks.
    var isLow: Bool { self == .beginner || self == .easy }
}

/// Every user preference, persisted in UserDefaults and observed by the whole app.
@Observable
final class AppSettings {
    static let shared = AppSettings()

    @ObservationIgnored private let defaults = UserDefaults.standard

    // General
    var language: AppLanguage { didSet { defaults.set(language.rawValue, forKey: SettingsKey.language) } }
    var appearance: Appearance { didSet { defaults.set(appearance.rawValue, forKey: SettingsKey.appearance) } }

    // Controls
    var mouseSensitivity: Double { didSet { save(mouseSensitivity, "mouseSensitivity") } }
    var invertY: Bool { didSet { save(invertY, "invertY") } }
    var zoomSensitivity: Double { didSet { save(zoomSensitivity, "zoomSensitivity") } }
    var touchControlScale: Double { didSet { save(touchControlScale, "touchControlScale") } }
    var touchControlOpacity: Double { didSet { save(touchControlOpacity, "touchControlOpacity") } }
    var gyroAim: Bool { didSet { save(gyroAim, "gyroAim") } }
    var haptics: Bool { didSet { save(haptics, "haptics") } }
    var autoFire: Bool { didSet { save(autoFire, "autoFire") } }
    var gyroSensitivity: Double { didSet { save(gyroSensitivity, "gyroSensitivity") } }
    /// Controller sticks: how far a stick must move before it counts, and how fast the right stick turns.
    var stickDeadZone: Double { didSet { save(stickDeadZone, "stickDeadZone") } }
    var stickSensitivity: Double { didSet { save(stickSensitivity, "stickSensitivity") } }
    var keyBindings: KeyBindings { didSet { saveJSON(keyBindings, "keyBindings") } }
    /// Offsets of the touch buttons moved by the player, by button id, in points.
    var touchLayout: [String: CGPoint] { didSet { saveJSON(touchLayout.mapValues { [$0.x, $0.y] }, "touchLayout") } }

    // Graphics
    var viewDistance: Double { didSet { save(viewDistance, "viewDistance") } }
    var fieldOfView: Double { didSet { save(fieldOfView, "fieldOfView") } }
    var fpsLimit: Int { didSet { save(fpsLimit, "fpsLimit") } }
    var particleQuality: ParticleQuality { didSet { save(particleQuality.rawValue, "particleQuality") } }
    var shadows: Bool { didSet { save(shadows, "shadows") } }
    var showFPS: Bool { didSet { save(showFPS, "showFPS") } }
    var crosshairColor: CrosshairColor { didSet { save(crosshairColor.rawValue, "crosshairColor") } }
    var crosshairThickness: Double { didSet { save(crosshairThickness, "crosshairThickness") } }
    var crosshairSize: Double { didSet { save(crosshairSize, "crosshairSize") } }
    var crosshairGap: Double { didSet { save(crosshairGap, "crosshairGap") } }
    var crosshairDot: Bool { didSet { save(crosshairDot, "crosshairDot") } }
    var crosshairDynamic: Bool { didSet { save(crosshairDynamic, "crosshairDynamic") } }
    var crosshairOpacity: Double { didSet { save(crosshairOpacity, "crosshairOpacity") } }
    /// Lower frame rate, resolution, view distance and effects to save battery.
    var batterySaver: Bool { didSet { save(batterySaver, "batterySaver") } }
    /// Progress and statistics follow the player to their other devices through iCloud.
    var iCloudSync: Bool { didSet { save(iCloudSync, "iCloudSync") } }

    // Audio
    var masterVolume: Double { didSet { save(masterVolume, "masterVolume") } }
    var effectsVolume: Double { didSet { save(effectsVolume, "effectsVolume") } }
    var musicVolume: Double { didSet { save(musicVolume, "musicVolume") } }
    var voiceVolume: Double { didSet { save(voiceVolume, "voiceVolume") } }
    var weaponsVolume: Double { didSet { save(weaponsVolume, "weaponsVolume") } }
    var footstepsVolume: Double { didSet { save(footstepsVolume, "footstepsVolume") } }
    var worldVolume: Double { didSet { save(worldVolume, "worldVolume") } }
    var interfaceVolume: Double { didSet { save(interfaceVolume, "interfaceVolume") } }

    // Game
    var showDamage: Bool { didSet { save(showDamage, "showDamage") } }
    var showHitMarker: Bool { didSet { save(showHitMarker, "showHitMarker") } }
    /// Red pulsing screen edges and a heartbeat when health is low.
    var lowHealthWarning: Bool { didSet { save(lowHealthWarning, "lowHealthWarning") } }
    /// Call-outs for quick kills (double, triple, ace).
    var showStreaks: Bool { didSet { save(showStreaks, "showStreaks") } }
    var showCompass: Bool { didSet { save(showCompass, "showCompass") } }
    /// The crosshair turns dark over bright blocks so it stays readable on snow and sand.
    var adaptiveCrosshair: Bool { didSet { save(adaptiveCrosshair, "adaptiveCrosshair") } }
    /// Bullets, fire and grenades also hurt teammates, at half strength.
    var friendlyFire: Bool { didSet { save(friendlyFire, "friendlyFire") } }
    /// Falling snow and drifting dust on the maps that have them.
    var weatherEffects: Bool { didSet { save(weatherEffects, "weatherEffects") } }
    var showKillFeed: Bool { didSet { save(showKillFeed, "showKillFeed") } }
    var showRadar: Bool { didSet { save(showRadar, "showRadar") } }
    var reduceFlashes: Bool { didSet { save(reduceFlashes, "reduceFlashes") } }
    /// Darker plates behind the HUD and no see-through panels.
    var highContrastHUD: Bool { didSet { save(highContrastHUD, "highContrastHUD") } }
    /// Arrows around the crosshair for enemy footsteps, shots and explosions.
    var visualSounds: Bool { didSet { save(visualSounds, "visualSounds") } }
    /// Music during matches, quieter than in the menus.
    var matchMusic: Bool { didSet { save(matchMusic, "matchMusic") } }
    /// Controllers and touch: the aim slows down over an enemy and follows it a little.
    var aimAssist: Bool { didSet { save(aimAssist, "aimAssist") } }
    var colorblindTeams: Bool { didSet { save(colorblindTeams, "colorblindTeams") } }
    var hudScale: Double { didSet { save(hudScale, "hudScale") } }
    var hudOpacity: Double { didSet { save(hudOpacity, "hudOpacity") } }
    /// Mirrors the touch controls: joystick on the right, buttons on the left.
    var leftHanded: Bool { didSet { save(leftHanded, "leftHanded") } }
    var grenadeTrajectory: Bool { didSet { save(grenadeTrajectory, "grenadeTrajectory") } }
    var botDifficulty: BotDifficulty { didSet { save(botDifficulty.rawValue, "botDifficulty") } }
    var playerName: String { didSet { save(playerName, "playerName") } }

    private init() {
        let d = UserDefaults.standard
        language = AppLanguage(rawValue: d.string(forKey: SettingsKey.language) ?? "") ?? .systemDefault
        appearance = Appearance(rawValue: d.string(forKey: SettingsKey.appearance) ?? "") ?? .system
        mouseSensitivity = d.object(forKey: "mouseSensitivity") as? Double ?? 2.5
        invertY = d.bool(forKey: "invertY")
        zoomSensitivity = d.object(forKey: "zoomSensitivity") as? Double ?? 1
        touchControlScale = d.object(forKey: "touchControlScale") as? Double ?? 1
        touchControlOpacity = d.object(forKey: "touchControlOpacity") as? Double ?? 0.75
        gyroAim = d.bool(forKey: "gyroAim")
        haptics = d.object(forKey: "haptics") as? Bool ?? true
        autoFire = d.bool(forKey: "autoFire")
        gyroSensitivity = d.object(forKey: "gyroSensitivity") as? Double ?? 1
        keyBindings = Self.loadJSON(KeyBindings.self, "keyBindings", d) ?? .standard
        touchLayout = (Self.loadJSON([String: [Double]].self, "touchLayout", d) ?? [:]).compactMapValues { $0.count == 2 ? CGPoint(x: $0[0], y: $0[1]) : nil }
        viewDistance = d.object(forKey: "viewDistance") as? Double ?? 140
        fieldOfView = d.object(forKey: "fieldOfView") as? Double ?? 90
        fpsLimit = d.object(forKey: "fpsLimit") as? Int ?? 60
        particleQuality = ParticleQuality(rawValue: d.object(forKey: "particleQuality") as? Int ?? 2) ?? .high
        shadows = d.object(forKey: "shadows") as? Bool ?? true
        showFPS = d.bool(forKey: "showFPS")
        crosshairColor = CrosshairColor(rawValue: d.string(forKey: "crosshairColor") ?? "") ?? .green
        crosshairThickness = d.object(forKey: "crosshairThickness") as? Double ?? 2
        crosshairSize = d.object(forKey: "crosshairSize") as? Double ?? 9
        crosshairGap = d.object(forKey: "crosshairGap") as? Double ?? 4
        crosshairDot = d.bool(forKey: "crosshairDot")
        crosshairDynamic = d.object(forKey: "crosshairDynamic") as? Bool ?? true
        crosshairOpacity = d.object(forKey: "crosshairOpacity") as? Double ?? 1
        batterySaver = d.bool(forKey: "batterySaver")
        iCloudSync = d.object(forKey: "iCloudSync") as? Bool ?? true
        masterVolume = d.object(forKey: "masterVolume") as? Double ?? 0.8
        effectsVolume = d.object(forKey: "effectsVolume") as? Double ?? 1
        musicVolume = d.object(forKey: "musicVolume") as? Double ?? 0.55
        voiceVolume = d.object(forKey: "voiceVolume") as? Double ?? 0.8
        weaponsVolume = d.object(forKey: "weaponsVolume") as? Double ?? 1
        footstepsVolume = d.object(forKey: "footstepsVolume") as? Double ?? 1
        worldVolume = d.object(forKey: "worldVolume") as? Double ?? 1
        interfaceVolume = d.object(forKey: "interfaceVolume") as? Double ?? 1
        showDamage = d.object(forKey: "showDamage") as? Bool ?? true
        showHitMarker = d.object(forKey: "showHitMarker") as? Bool ?? true
        lowHealthWarning = d.object(forKey: "lowHealthWarning") as? Bool ?? true
        showStreaks = d.object(forKey: "showStreaks") as? Bool ?? true
        showCompass = d.object(forKey: "showCompass") as? Bool ?? true
        adaptiveCrosshair = d.object(forKey: "adaptiveCrosshair") as? Bool ?? true
        friendlyFire = d.bool(forKey: "friendlyFire")
        stickDeadZone = d.object(forKey: "stickDeadZone") as? Double ?? 0.14
        stickSensitivity = d.object(forKey: "stickSensitivity") as? Double ?? 1
        weatherEffects = d.object(forKey: "weatherEffects") as? Bool ?? true
        showKillFeed = d.object(forKey: "showKillFeed") as? Bool ?? true
        showRadar = d.object(forKey: "showRadar") as? Bool ?? true
        // Until the player chooses, follow the system's Dim Flashing Lights.
        reduceFlashes = d.object(forKey: "reduceFlashes") as? Bool ?? MADimFlashingLightsEnabled()
        highContrastHUD = d.bool(forKey: "highContrastHUD")
        visualSounds = d.bool(forKey: "visualSounds")
        matchMusic = d.object(forKey: "matchMusic") as? Bool ?? true
        aimAssist = d.object(forKey: "aimAssist") as? Bool ?? true
        colorblindTeams = d.bool(forKey: "colorblindTeams")
        hudScale = d.object(forKey: "hudScale") as? Double ?? 1
        hudOpacity = d.object(forKey: "hudOpacity") as? Double ?? 1
        leftHanded = d.bool(forKey: "leftHanded")
        grenadeTrajectory = d.object(forKey: "grenadeTrajectory") as? Bool ?? true
        botDifficulty = BotDifficulty(rawValue: d.string(forKey: "botDifficulty") ?? "") ?? .normal
        // Not saved until the player types a name, so it follows the language: "Player" or "Jogador".
        playerName = d.string(forKey: "playerName") ?? L10n.string("score.player")
        if d.string(forKey: SettingsKey.language) == nil {
            d.set(language.rawValue, forKey: SettingsKey.language)
        }
    }

    var locale: Locale { Locale(identifier: language.rawValue) }

    func resetControls() {
        mouseSensitivity = 2.5
        invertY = false
        zoomSensitivity = 1
        touchControlScale = 1
        touchControlOpacity = 0.75
        keyBindings = .standard
        touchLayout = [:]
        autoFire = false
        gyroAim = false
        gyroSensitivity = 1
    }

    func resetCrosshair() {
        crosshairColor = .green
        crosshairThickness = 2
        crosshairSize = 9
        crosshairGap = 4
        crosshairDot = false
        crosshairDynamic = true
        crosshairOpacity = 1
    }

    // MARK: Values in use, after the battery saver

    var effectiveFPS: Int { batterySaver ? 30 : fpsLimit }
    var effectiveViewDistance: Double { batterySaver ? min(viewDistance, 96) : viewDistance }
    var effectiveParticles: ParticleQuality { batterySaver ? .low : particleQuality }
    var effectiveShadows: Bool { batterySaver ? false : shadows }
    /// Fraction of the screen's pixel density the game renders at.
    var renderScale: Double { batterySaver ? 0.75 : 1 }

    /// Volume of one kind of sound, before the effects and master volumes.
    func volume(for mix: SoundMix) -> Float {
        switch mix {
        case .interface: Float(interfaceVolume)
        case .weapons: Float(weaponsVolume)
        case .footsteps: Float(footstepsVolume)
        case .world: Float(worldVolume)
        }
    }

    private func save(_ value: Any, _ key: String) {
        defaults.set(value, forKey: key)
    }

    private func saveJSON<T: Encodable>(_ value: T, _ key: String) {
        if let data = try? JSONEncoder().encode(value) { defaults.set(data, forKey: key) }
    }

    private static func loadJSON<T: Decodable>(_ type: T.Type, _ key: String, _ d: UserDefaults) -> T? {
        guard let data = d.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }
}
