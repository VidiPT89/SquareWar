//
//  ScreenshotTests.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Testing
import Foundation
import Metal
import ImageIO
import UniformTypeIdentifiers
import simd
import SwiftUI
import AppKit
@testable import SquareWar

/// Renders each map offscreen during a bot match, checks the image is not blank and times the frames.
/// Set TEST_RUNNER_SQWAR_SHOTS to a folder to keep the PNGs.
@MainActor
struct ScreenshotTests {
    static let folder = ProcessInfo.processInfo.environment["SQWAR_SHOTS"]

    @Test(arguments: [MapID.sandstoneCitadel, .frostbyteStation, .harbor17, .blocktownOffice, .jungleRuins, .pixelArena,
                      .metroLine, .millbrookVillage, .reactorPlant, .skylineRooftops])
    func rendersMap(_ map: MapID) async throws {
        guard let device = MTLCreateSystemDefaultDevice(), let renderer = Renderer(device: device) else { return }
        let mode: GameMode = map == .blocktownOffice ? .hostageRescue : (map == .pixelArena ? .teamDeathmatch : .bombDefusal)
        let session = GameSession(config: GameConfig(mode: mode, map: map, team: .attackers, botsPerTeam: 5, difficulty: .normal),
                                  world: MapLibrary.make(map))
        session.worldDidLoad()
        // Let the round start and the bots spread out.
        for _ in 0..<Int(GameConstants.tickRate * 22) { session.tick(GameSession.tick) }
        // Look towards the nearest group of teammates or enemies, from a little behind.
        if let target = session.bots.filter(\.alive).min(by: { simd_distance($0.body.position, session.body.position) < simd_distance($1.body.position, session.body.position) }) {
            let d = target.body.position - session.body.position
            session.yaw = atan2(d.x, -d.z)
            session.pitch = -0.05
        }
        let (image, gpu) = await renderer.renderOffscreen(session, width: 1600, height: 900, warmup: 30)
        let cg = try #require(image)
        #expect(cg.width == 1600)
        // Not a blank frame: the centre rows hold many different colours.
        let data = try #require(cg.dataProvider?.data as Data?)
        var colours = Set<UInt32>()
        for y in stride(from: 100, to: 800, by: 25) {
            for x in stride(from: 0, to: 1600, by: 40) {
                let i = y * cg.bytesPerRow + x * 4
                colours.insert(UInt32(data[i]) >> 3 | (UInt32(data[i + 1]) >> 3) << 5 | (UInt32(data[i + 2]) >> 3) << 10)
            }
        }
        #expect(colours.count > 40, "frame looks blank: \(colours.count) colours")
        print("[frame] \(map.rawValue): GPU \(String(format: "%.2f", gpu)) ms at 1600×900 with 4× MSAA")
        if let folder = Self.folder {
            Self.write(cg, to: folder, name: map.rawValue)
            // The same frame with the SwiftUI HUD on top, as the player sees it.
            let settings = AppSettings.shared
            let composed = ZStack {
                Image(decorative: cg, scale: 1).resizable()
                HUDView(session: session)
            }
            .frame(width: 1600, height: 900)
            .environment(settings)
            .environment(AppRouter())
            .environment(\.locale, settings.locale)
            .environment(\.colorScheme, .dark)
            let renderer = ImageRenderer(content: composed)
            renderer.scale = 1
            if let full = renderer.cgImage { Self.write(full, to: folder, name: "\(map.rawValue)-hud") }
        }
        session.shutdown()
    }

    private static func write(_ image: CGImage, to folder: String, name: String) {
        let url = URL(fileURLWithPath: folder).appendingPathComponent("\(name).png")
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else { return }
        CGImageDestinationAddImage(dest, image, nil)
        CGImageDestinationFinalize(dest)
    }

    /// Times the simulation and frame building on the CPU for a full 5 against 5 match.
    @Test func simulationBudget() {
        let session = GameSession(config: GameConfig(mode: .bombDefusal, map: .sandstoneCitadel, team: .attackers, botsPerTeam: 5, difficulty: .hard),
                                  world: MapLibrary.make(.sandstoneCitadel))
        session.worldDidLoad()
        for _ in 0..<Int(GameConstants.tickRate * 20) { session.tick(GameSession.tick) }
        let start = DispatchTime.now().uptimeNanoseconds
        let frames = 600
        for _ in 0..<frames { _ = session.frame(dt: 1 / 60, aspect: 16 / 9) }
        let ms = Double(DispatchTime.now().uptimeNanoseconds - start) / 1e6 / Double(frames)
        print("[frame] CPU \(String(format: "%.2f", ms)) ms per 60 Hz frame (simulation and scene)")
        #expect(ms < 8, "CPU frame cost \(ms) ms")
        session.shutdown()
    }
}


@MainActor
struct TacticalMenuRenderTests {
    @Test(arguments: ["en", "pt-PT"])
    func buyMenuOnCompactScreen(_ language: String) throws {
        let session = GameSession(config: GameConfig(mode: .freeTraining, map: .pixelArena), world: MapLibrary.make(.pixelArena))
        defer { session.shutdown() }
        session.buyOpen = true
        session.updateHUD(dt: 0.11)
        let content = BuyMenuView(session: session)
            .padding(12)
            .frame(width: 720, height: 330)
            .environment(\.locale, Locale(identifier: language))
        let view = NSHostingView(rootView: content)
        view.frame = NSRect(x: 0, y: 0, width: 720, height: 330)
        view.layoutSubtreeIfNeeded()
        let bitmap = try #require(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let image = try #require(bitmap.cgImage)
        #expect(image.width >= 720 && image.height >= 330)
        let url = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("squarewar-buy-\(language).png")
        try bitmap.representation(using: .png, properties: [:])?.write(to: url)
        print("[buy-menu] \(url.path)")
    }
}
