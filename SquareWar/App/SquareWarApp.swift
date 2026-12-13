//
//  SquareWarApp.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI

@main
struct SquareWarApp: App {
    @State private var settings = AppSettings.shared
    @State private var router = AppRouter()
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(settings)
                .environment(router)
                .environment(\.locale, settings.locale)
                .preferredColorScheme(settings.appearance.colorScheme)
                .onAppear {
                    AudioEngine.shared.start()
                    applyAppearance()
                    GameCenter.shared.signIn()
                    CloudSync.shared.start()
                }
                .onChange(of: scenePhase) { _, phase in if phase == .active { AudioEngine.shared.resume() } }
                .onChange(of: settings.iCloudSync) { _, on in if on { CloudSync.shared.start() } }
                .onChange(of: settings.appearance) { applyAppearance() }
                .onChange(of: settings.masterVolume) { AudioEngine.shared.applyVolumes() }
                .onChange(of: settings.effectsVolume) { AudioEngine.shared.applyVolumes() }
                .onChange(of: settings.musicVolume) { AudioEngine.shared.applyVolumes() }
                .onChange(of: settings.worldVolume) { AudioEngine.shared.applyVolumes() }
                #if os(macOS)
                .frame(minWidth: 960, minHeight: 600)
                #endif
        }
        #if os(macOS)
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 1280, height: 800)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
        #endif
    }

    /// On macOS `preferredColorScheme(nil)` does not always return to the system look, so the app appearance is set too.
    private func applyAppearance() {
        #if os(macOS)
        switch settings.appearance {
        case .system: NSApp.appearance = nil
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        }
        #endif
    }
}
