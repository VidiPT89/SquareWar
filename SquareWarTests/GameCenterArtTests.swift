//
//  GameCenterArtTests.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Testing
import Foundation
import SwiftUI
import ImageIO
import UniformTypeIdentifiers
@testable import SquareWar

/// Every achievement has a Game Center identifier, and the artwork for App Store Connect
/// (1024×1024, no transparency) is drawn from the game's own style.
/// Set TEST_RUNNER_SQWAR_GC_ART to a folder to write the PNGs.
@MainActor
struct GameCenterArtTests {
    @Test func identifiersAreUnique() {
        let ids = Achievement.allCases.map(GameCenter.identifier)
        #expect(Set(ids).count == ids.count)
        #expect(ids.allSatisfy { $0.count <= 100 && $0.hasPrefix("sw.") })
        #expect(Set(GameCenter.Board.allCases.map(\.rawValue)).isDisjoint(with: ids))
    }

    @Test func drawsAchievementArt() throws {
        guard let folder = ProcessInfo.processInfo.environment["SQWAR_GC_ART"] else { return }
        for (i, a) in Achievement.allCases.enumerated() {
            try write(AchievementArt(symbol: a.symbol, hue: Double(i) / Double(Achievement.allCases.count)), to: folder, name: GameCenter.identifier(a))
        }
        try write(AchievementArt(symbol: "chart.bar.fill", hue: 0.08), to: folder, name: GameCenter.Board.experience.rawValue)
        try write(AchievementArt(symbol: "target", hue: 0.55), to: folder, name: GameCenter.Board.aimLab.rawValue)
        try write(AchievementArt(symbol: "scope", hue: 0.0), to: folder, name: GameCenter.Board.kills.rawValue)
    }

    private func write(_ view: some View, to folder: String, name: String) throws {
        let renderer = ImageRenderer(content: view.frame(width: 1024, height: 1024))
        renderer.scale = 1
        renderer.isOpaque = true
        let image = try #require(renderer.cgImage)
        #expect(image.width == 1024 && image.height == 1024)
        let url = URL(fileURLWithPath: folder).appendingPathComponent("\(name).png")
        let dest = try #require(CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(dest, image, nil)
        #expect(CGImageDestinationFinalize(dest))
    }
}

/// A square badge: dark voxel background, a coloured block with a pixel-cut outline and the symbol in the middle.
private struct AchievementArt: View {
    let symbol: String
    let hue: Double

    var body: some View {
        let accent = Color(hue: hue, saturation: 0.75, brightness: 0.95)
        ZStack {
            Palette.ink
            // A faint grid of blocks.
            Canvas { context, size in
                let cell = size.width / 16
                for y in 0..<16 { for x in 0..<16 where (x + y) % 2 == 0 {
                    context.fill(Path(CGRect(x: CGFloat(x) * cell, y: CGFloat(y) * cell, width: cell, height: cell)), with: .color(.white.opacity(0.025)))
                } }
            }
            PixelCornerShape(step: 48)
                .fill(LinearGradient(colors: [accent, accent.opacity(0.55)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .frame(width: 720, height: 720)
            PixelCornerShape(step: 40)
                .fill(Palette.ink.opacity(0.88))
                .frame(width: 600, height: 600)
            Image(systemName: symbol)
                .resizable()
                .scaledToFit()
                .frame(width: 330, height: 330)
                .foregroundStyle(LinearGradient(colors: [.white, accent], startPoint: .top, endPoint: .bottom))
            PixelCornerShape(step: 48)
                .stroke(Palette.amber, lineWidth: 18)
                .frame(width: 760, height: 760)
        }
    }
}
