//
//  Textures.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation

/// The 16×16 pixel-art textures of the world, all generated from code.
nonisolated enum Texture: UInt8, CaseIterable, Sendable {
    case sand, sandRipple, sandstone, sandstoneTop, sandstoneBrick, sandstoneSmooth, sandstoneChiseled
    case stone, cobble, planks, crate, crateTop, glass, metal, grassTop, grassSide, dirt, leaves
    case logSide, logTop, lamp, clayRed, clayBlue, clayWhite, tiles, brick, bedrock
    case awningRed, awningCream, target, concrete, concreteDark, gravel, paintRed, paintBlue
    case hayTop, haySide, barrelTop, barrelSide
    case ladder, snow, ice, water, containerTop, containerRed, containerBlue, containerGreen, containerYellow
    case metalGrate, carpet, officeWall, ceilingTile, mossStone, darkPlanks, jungleLeaves, mud, steelBeam, hazard
    case arenaBlue, arenaOrange, arenaWhite

    static let size = 16

    var isEmissive: Bool { self == .lamp }
}

/// Generates RGBA8 pixels for every texture, deterministic so the world looks the same on every device.
nonisolated enum TextureGenerator {
    struct RGB { var r: Float; var g: Float; var b: Float }

    static func pixels(for texture: Texture) -> [UInt8] {
        let n = Texture.size
        var out = [UInt8](repeating: 255, count: n * n * 4)
        let seed = Int(texture.rawValue) * 97 + 13
        for y in 0..<n {
            for x in 0..<n {
                let (c, a) = color(texture, x, y, seed)
                let i = (y * n + x) * 4
                out[i] = UInt8(MathX.clamp(c.r, 0, 1) * 255)
                out[i + 1] = UInt8(MathX.clamp(c.g, 0, 1) * 255)
                out[i + 2] = UInt8(MathX.clamp(c.b, 0, 1) * 255)
                out[i + 3] = UInt8(MathX.clamp(a, 0, 1) * 255)
            }
        }
        return out
    }

    private static func noise(_ x: Int, _ y: Int, _ seed: Int) -> Float { Hash.unit(x, y, 0, seed: seed) }

    private static func shade(_ c: RGB, _ k: Float) -> RGB { RGB(r: c.r * k, g: c.g * k, b: c.b * k) }

    private static func mix(_ a: RGB, _ b: RGB, _ t: Float) -> RGB {
        RGB(r: a.r + (b.r - a.r) * t, g: a.g + (b.g - a.g) * t, b: a.b + (b.b - a.b) * t)
    }

    private static func speckle(_ base: RGB, _ x: Int, _ y: Int, _ seed: Int, _ amount: Float) -> RGB {
        shade(base, 1 + (noise(x, y, seed) - 0.5) * amount)
    }

    /// Distance to the nearest and second nearest of a few random points, wrapped so the texture tiles.
    private static func cells(_ x: Int, _ y: Int, _ seed: Int, count: Int) -> (Float, Float, Int) {
        var d1: Float = 99, d2: Float = 99, id = 0
        for k in 0..<count {
            let px = noise(k, 1, seed) * 16, py = noise(k, 2, seed) * 16
            for ox in [-16, 0, 16] {
                for oy in [-16, 0, 16] {
                    let dx = Float(x) + 0.5 - (px + Float(ox)), dy = Float(y) + 0.5 - (py + Float(oy))
                    let d = (dx * dx + dy * dy).squareRoot()
                    if d < d1 { d2 = d1; d1 = d; id = k } else if d < d2 { d2 = d }
                }
            }
        }
        return (d1, d2, id)
    }

    // swiftlint:disable:next cyclomatic_complexity function_body_length
    private static func color(_ t: Texture, _ x: Int, _ y: Int, _ s: Int) -> (RGB, Float) {
        let edge = x == 0 || y == 0 || x == 15 || y == 15
        if let extra = extraColor(t, x, y, s, edge) { return extra }
        switch t {
        case .sand:
            var c = speckle(RGB(r: 0.89, g: 0.79, b: 0.56), x, y, s, 0.14)
            if noise(x, y, s + 1) > 0.93 { c = shade(c, 0.82) }
            return (c, 1)
        case .sandRipple:
            var c = speckle(RGB(r: 0.9, g: 0.8, b: 0.57), x, y, s, 0.1)
            let wave = (Float(y) + sin(Float(x) * 0.7) * 1.4).truncatingRemainder(dividingBy: 5)
            if wave < 1 { c = shade(c, 0.88) } else if wave < 2 { c = shade(c, 1.05) }
            return (c, 1)
        case .sandstone:
            let base = RGB(r: 0.86, g: 0.74, b: 0.52)
            var c = speckle(base, x, y, s, 0.08)
            if y < 3 { c = shade(c, 1.07) }
            if y == 3 || y == 10 { c = shade(c, 0.86) }
            if y > 12 { c = shade(c, 0.95) }
            if noise(x, y, s + 4) > 0.9 { c = shade(c, 0.9) }
            return (c, 1)
        case .sandstoneTop:
            var c = speckle(RGB(r: 0.88, g: 0.77, b: 0.55), x, y, s, 0.07)
            if edge { c = shade(c, 0.9) }
            return (c, 1)
        case .sandstoneBrick:
            var c = speckle(RGB(r: 0.86, g: 0.74, b: 0.53), x, y, s, 0.08)
            let row = y / 4
            let offset = row % 2 == 0 ? 0 : 4
            if y % 4 == 3 || (x + offset) % 8 == 7 { c = shade(c, 0.72) }
            else if y % 4 == 0 { c = shade(c, 1.06) }
            return (c, 1)
        case .sandstoneSmooth:
            var c = speckle(RGB(r: 0.91, g: 0.82, b: 0.62), x, y, s, 0.04)
            if edge { c = shade(c, 0.93) }
            return (c, 1)
        case .sandstoneChiseled:
            var c = speckle(RGB(r: 0.86, g: 0.74, b: 0.52), x, y, s, 0.06)
            let inFrame = x == 1 || y == 1 || x == 14 || y == 14
            let inner = (x >= 5 && x <= 10 && (y == 5 || y == 10)) || (y >= 5 && y <= 10 && (x == 5 || x == 10))
            let core = x >= 7 && x <= 8 && y >= 7 && y <= 8
            if inFrame || inner || core { c = shade(c, 0.74) }
            if edge { c = shade(c, 1.06) }
            return (c, 1)
        case .stone:
            var c = speckle(RGB(r: 0.52, g: 0.52, b: 0.53), x, y, s, 0.18)
            if noise(x / 3, y / 3, s + 2) > 0.75 { c = shade(c, 0.88) }
            return (c, 1)
        case .cobble:
            let (d1, d2, id) = cells(x, y, s, count: 7)
            var c = shade(RGB(r: 0.55, g: 0.55, b: 0.55), 0.85 + noise(id, 7, s) * 0.3)
            c = speckle(c, x, y, s, 0.1)
            if d2 - d1 < 1.3 { c = RGB(r: 0.3, g: 0.3, b: 0.31) }
            return (c, 1)
        case .planks:
            let plank = y / 4
            var c = shade(RGB(r: 0.64, g: 0.47, b: 0.27), 0.88 + noise(plank, 3, s) * 0.24)
            if noise(x, plank, s + 5) > 0.7 { c = shade(c, 0.93) }
            if y % 4 == 3 { c = shade(c, 0.62) }
            let cut = (plank * 7 + 3) % 16
            if x == cut { c = shade(c, 0.7) }
            return (speckle(c, x, y, s, 0.06), 1)
        case .crate, .crateTop:
            var c = shade(RGB(r: 0.72, g: 0.54, b: 0.31), 0.92 + noise(x, y / 4, s) * 0.12)
            let frame = x < 2 || y < 2 || x > 13 || y > 13
            let brace = t == .crate && (abs(x - y) < 2)
            if frame || brace { c = RGB(r: 0.5, g: 0.35, b: 0.19) }
            if !frame && !brace && y % 4 == 1 { c = shade(c, 0.85) }
            if (x == 2 || x == 13) && (y == 2 || y == 13) { c = RGB(r: 0.32, g: 0.32, b: 0.34) }
            return (speckle(c, x, y, s, 0.05), 1)
        case .glass:
            if edge { return (RGB(r: 0.86, g: 0.95, b: 1), 0.95) }
            let streak = (x + y == 11 || x + y == 12 || x + y == 21)
            if streak { return (RGB(r: 1, g: 1, b: 1), 0.55) }
            return (RGB(r: 0.6, g: 0.82, b: 0.92), 0.22)
        case .metal:
            var c = speckle(RGB(r: 0.56, g: 0.6, b: 0.64), x, y, s, 0.05)
            if y % 2 == 0 { c = shade(c, 1.03) }
            if edge { c = shade(c, 0.75) }
            if (x == 2 || x == 13) && (y == 2 || y == 13) { c = RGB(r: 0.8, g: 0.82, b: 0.85) }
            return (c, 1)
        case .grassTop:
            return (speckle(RGB(r: 0.38, g: 0.6, b: 0.24), x, y, s, 0.25), 1)
        case .grassSide:
            let depth = 3 + Int(noise(x, 0, s) * 2.5)
            if y < depth { return (speckle(RGB(r: 0.38, g: 0.6, b: 0.24), x, y, s, 0.2), 1) }
            return (speckle(RGB(r: 0.5, g: 0.36, b: 0.24), x, y, s + 9, 0.2), 1)
        case .dirt:
            return (speckle(RGB(r: 0.5, g: 0.36, b: 0.24), x, y, s, 0.22), 1)
        case .leaves:
            if noise(x, y, s + 3) < 0.16 { return (RGB(r: 0, g: 0, b: 0), 0) }
            var c = speckle(RGB(r: 0.28, g: 0.52, b: 0.2), x, y, s, 0.4)
            if noise(x, y, s + 8) > 0.85 { c = RGB(r: 0.45, g: 0.68, b: 0.28) }
            return (c, 1)
        case .logSide:
            var c = speckle(RGB(r: 0.44, g: 0.31, b: 0.19), x, y, s, 0.12)
            if x % 4 == 0 || noise(x, y / 3, s) > 0.8 { c = shade(c, 0.75) }
            return (c, 1)
        case .logTop:
            let d = ((Float(x) - 7.5) * (Float(x) - 7.5) + (Float(y) - 7.5) * (Float(y) - 7.5)).squareRoot()
            var c = RGB(r: 0.7, g: 0.55, b: 0.34)
            if Int(d) % 3 == 0 { c = shade(c, 0.82) }
            if d > 6.5 { c = RGB(r: 0.44, g: 0.31, b: 0.19) }
            return (speckle(c, x, y, s, 0.06), 1)
        case .lamp:
            let d = max(abs(Float(x) - 7.5), abs(Float(y) - 7.5))
            if d > 6.5 { return (RGB(r: 0.35, g: 0.28, b: 0.2), 1) }
            if d > 5.5 { return (RGB(r: 0.62, g: 0.48, b: 0.28), 1) }
            let glow = 1 - d / 8
            return (RGB(r: 1, g: 0.86 + glow * 0.1, b: 0.5 + glow * 0.35), 1)
        case .clayRed:
            return (speckle(RGB(r: 0.7, g: 0.33, b: 0.23), x, y, s, 0.07), 1)
        case .clayBlue:
            return (speckle(RGB(r: 0.25, g: 0.42, b: 0.62), x, y, s, 0.07), 1)
        case .clayWhite:
            return (speckle(RGB(r: 0.9, g: 0.88, b: 0.83), x, y, s, 0.05), 1)
        case .tiles:
            var c = shade(RGB(r: 0.76, g: 0.5, b: 0.34), 0.9 + noise(x / 8, y / 8, s) * 0.2)
            if x % 8 == 7 || y % 8 == 7 { c = RGB(r: 0.86, g: 0.8, b: 0.7) }
            return (speckle(c, x, y, s, 0.05), 1)
        case .brick:
            var c = shade(RGB(r: 0.62, g: 0.3, b: 0.22), 0.88 + noise(x / 8 + (y / 4) * 3, y / 4, s) * 0.22)
            let offset = (y / 4) % 2 == 0 ? 0 : 4
            if y % 4 == 3 || (x + offset) % 8 == 7 { c = RGB(r: 0.78, g: 0.74, b: 0.68) }
            return (speckle(c, x, y, s, 0.06), 1)
        case .bedrock:
            return (speckle(RGB(r: 0.25, g: 0.25, b: 0.26), x, y, s, 0.5), 1)
        case .awningRed:
            let stripe = (x / 4) % 2 == 0
            return (speckle(stripe ? RGB(r: 0.76, g: 0.2, b: 0.18) : RGB(r: 0.94, g: 0.9, b: 0.82), x, y, s, 0.05), 1)
        case .awningCream:
            let stripe = (x / 4) % 2 == 0
            return (speckle(stripe ? RGB(r: 0.22, g: 0.5, b: 0.45) : RGB(r: 0.94, g: 0.9, b: 0.8), x, y, s, 0.05), 1)
        case .target:
            let d = ((Float(x) - 7.5) * (Float(x) - 7.5) + (Float(y) - 7.5) * (Float(y) - 7.5)).squareRoot()
            let ring = Int(d / 2) % 2 == 0
            return (ring ? RGB(r: 0.9, g: 0.22, b: 0.2) : RGB(r: 0.97, g: 0.96, b: 0.94), 1)
        case .concrete:
            var c = speckle(RGB(r: 0.78, g: 0.78, b: 0.76), x, y, s, 0.06)
            if noise(x, y, s + 2) > 0.95 { c = shade(c, 0.85) }
            return (c, 1)
        case .concreteDark:
            var c = speckle(RGB(r: 0.34, g: 0.35, b: 0.37), x, y, s, 0.1)
            if edge { c = shade(c, 0.85) }
            return (c, 1)
        case .gravel:
            let (d1, _, id) = cells(x, y, s, count: 12)
            var c = shade(RGB(r: 0.55, g: 0.52, b: 0.48), 0.75 + noise(id, 4, s) * 0.45)
            if d1 > 3.2 { c = shade(c, 0.7) }
            return (c, 1)
        case .paintRed:
            return (speckle(RGB(r: 0.78, g: 0.16, b: 0.13), x, y / 3, s, 0.1), 1)
        case .paintBlue:
            return (speckle(RGB(r: 0.16, g: 0.36, b: 0.78), x, y / 3, s, 0.1), 1)
        case .hayTop:
            var c = speckle(RGB(r: 0.85, g: 0.72, b: 0.3), x, y, s, 0.25)
            if edge { c = shade(c, 0.8) }
            return (c, 1)
        case .haySide:
            var c = speckle(RGB(r: 0.85, g: 0.72, b: 0.3), x, y, s, 0.25)
            if y == 4 || y == 11 { c = RGB(r: 0.6, g: 0.25, b: 0.15) }
            return (c, 1)
        case .barrelTop:
            let d = max(abs(Float(x) - 7.5), abs(Float(y) - 7.5))
            var c = RGB(r: 0.3, g: 0.46, b: 0.36)
            if d > 6 { c = shade(c, 0.7) }
            if x >= 10 && x <= 11 && y >= 3 && y <= 4 { c = RGB(r: 0.15, g: 0.15, b: 0.15) }
            return (speckle(c, x, y, s, 0.06), 1)
        case .barrelSide:
            var c = speckle(RGB(r: 0.3, g: 0.46, b: 0.36), x, y, s, 0.06)
            if y == 2 || y == 3 || y == 12 || y == 13 { c = RGB(r: 0.22, g: 0.3, b: 0.26) }
            if x == 0 || x == 15 { c = shade(c, 0.8) }
            return (c, 1)
        default:
            return (RGB(r: 1, g: 0, b: 1), 1)
        }
    }

    /// Textures of the arctic, harbour, office, jungle and arena maps.
    // swiftlint:disable:next cyclomatic_complexity function_body_length
    private static func extraColor(_ t: Texture, _ x: Int, _ y: Int, _ s: Int, _ edge: Bool) -> (RGB, Float)? {
        func container(_ base: RGB) -> (RGB, Float) {
            var c = speckle(base, x, y, s, 0.06)
            if x % 3 == 0 { c = shade(c, 0.78) } else if x % 3 == 1 { c = shade(c, 1.08) }
            if y == 0 || y == 15 { c = shade(c, 0.6) }
            if noise(x / 2, y / 2, s + 4) > 0.9 { c = mix(c, RGB(r: 0.45, g: 0.28, b: 0.18), 0.6) }
            return (c, 1)
        }
        switch t {
        case .ladder:
            let rail = x == 2 || x == 3 || x == 12 || x == 13
            let rung = (y % 4 == 1) && x > 2 && x < 13
            if rail || rung { return (speckle(RGB(r: 0.58, g: 0.42, b: 0.24), x, y, s, 0.15), 1) }
            return (RGB(r: 0, g: 0, b: 0), 0)
        case .snow:
            var c = speckle(RGB(r: 0.93, g: 0.95, b: 0.99), x, y, s, 0.06)
            if noise(x, y, s + 2) > 0.92 { c = RGB(r: 0.82, g: 0.88, b: 0.96) }
            return (c, 1)
        case .ice:
            var c = speckle(RGB(r: 0.68, g: 0.84, b: 0.96), x, y, s, 0.05)
            if x == y || x + 3 == y || (x - y) == 7 { c = RGB(r: 0.9, g: 0.96, b: 1) }
            return (c, 1)
        case .water:
            let wave = sin(Float(x) * 0.8 + Float(y) * 0.3) * 0.5 + 0.5
            return (RGB(r: 0.16 + wave * 0.06, g: 0.38 + wave * 0.08, b: 0.6 + wave * 0.1), 0.62)
        case .containerTop:
            var c = speckle(RGB(r: 0.42, g: 0.42, b: 0.44), x, y, s, 0.08)
            if edge { c = shade(c, 0.7) }
            return (c, 1)
        case .containerRed: return container(RGB(r: 0.72, g: 0.2, b: 0.15))
        case .containerBlue: return container(RGB(r: 0.18, g: 0.34, b: 0.66))
        case .containerGreen: return container(RGB(r: 0.2, g: 0.52, b: 0.3))
        case .containerYellow: return container(RGB(r: 0.86, g: 0.64, b: 0.14))
        case .metalGrate:
            if x % 4 == 0 || y % 4 == 0 || edge { return (speckle(RGB(r: 0.45, g: 0.47, b: 0.5), x, y, s, 0.1), 1) }
            return (RGB(r: 0, g: 0, b: 0), 0)
        case .carpet:
            var c = speckle(RGB(r: 0.28, g: 0.3, b: 0.4), x, y, s, 0.18)
            if (x + y) % 8 == 0 { c = shade(c, 0.85) }
            return (c, 1)
        case .officeWall:
            var c = speckle(RGB(r: 0.86, g: 0.83, b: 0.75), x, y, s, 0.04)
            if y >= 12 { c = RGB(r: 0.45, g: 0.36, b: 0.28) }
            if y == 11 { c = RGB(r: 0.6, g: 0.5, b: 0.38) }
            return (c, 1)
        case .ceilingTile:
            var c = speckle(RGB(r: 0.9, g: 0.9, b: 0.88), x, y, s, 0.05)
            if x == 0 || y == 0 { c = RGB(r: 0.7, g: 0.7, b: 0.7) }
            if noise(x, y, s + 6) > 0.95 { c = shade(c, 0.85) }
            return (c, 1)
        case .mossStone:
            var c = speckle(RGB(r: 0.52, g: 0.53, b: 0.52), x, y, s, 0.18)
            if noise(x / 2, y / 2, s + 7) > 0.55 { c = speckle(RGB(r: 0.34, g: 0.5, b: 0.26), x, y, s + 3, 0.3) }
            if y % 5 == 0 || (x + (y / 5) * 4) % 8 == 0 { c = shade(c, 0.72) }
            return (c, 1)
        case .darkPlanks:
            var c = speckle(RGB(r: 0.36, g: 0.25, b: 0.15), x, y, s, 0.12)
            if y % 4 == 3 { c = shade(c, 0.7) }
            if (x + (y / 4) * 5) % 16 == 0 { c = shade(c, 0.8) }
            return (c, 1)
        case .jungleLeaves:
            if noise(x, y, s + 3) < 0.12 { return (RGB(r: 0, g: 0, b: 0), 0) }
            var c = speckle(RGB(r: 0.16, g: 0.42, b: 0.15), x, y, s, 0.45)
            if noise(x, y, s + 8) > 0.86 { c = RGB(r: 0.3, g: 0.6, b: 0.22) }
            return (c, 1)
        case .mud:
            var c = speckle(RGB(r: 0.38, g: 0.28, b: 0.18), x, y, s, 0.25)
            if noise(x, y, s + 1) > 0.9 { c = RGB(r: 0.3, g: 0.22, b: 0.14) }
            return (c, 1)
        case .steelBeam:
            var c = speckle(RGB(r: 0.42, g: 0.44, b: 0.48), x, y, s, 0.05)
            if x < 2 || x > 13 { c = shade(c, 1.2) }
            if (x == 4 || x == 11) && y % 4 == 2 { c = RGB(r: 0.7, g: 0.72, b: 0.75) }
            return (c, 1)
        case .hazard:
            let stripe = ((x + y) / 4) % 2 == 0
            return (speckle(stripe ? RGB(r: 0.92, g: 0.74, b: 0.1) : RGB(r: 0.12, g: 0.12, b: 0.12), x, y, s, 0.06), 1)
        case .arenaBlue, .arenaOrange, .arenaWhite:
            let base = t == .arenaBlue ? RGB(r: 0.22, g: 0.42, b: 0.86) : (t == .arenaOrange ? RGB(r: 0.96, g: 0.5, b: 0.1) : RGB(r: 0.9, g: 0.9, b: 0.92))
            var c = speckle(base, x, y, s, 0.04)
            if edge { c = shade(c, 0.78) }
            if (x == 7 || x == 8) && (y == 7 || y == 8) { c = shade(c, 1.12) }
            return (c, 1)
        default:
            return nil
        }
    }
}
