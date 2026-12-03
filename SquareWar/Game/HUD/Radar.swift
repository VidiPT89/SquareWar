//
//  Radar.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI
import CoreGraphics

/// Top-down picture of the walkable areas, drawn once per map for the radar.
final class RadarMap {
    let image: CGImage?
    let width: Int
    let depth: Int

    init(world: World) {
        let width = world.sizeX
        let depth = world.sizeZ
        self.width = width
        self.depth = depth
        var pixels = [UInt8](repeating: 0, count: width * depth * 4)
        for z in 0..<depth {
            for x in 0..<width {
                var open = false
                var y = 1
                while y < world.sizeY - 2 {
                    if world.isSolid(x, y - 1, z) && !world.isSolid(x, y, z) && !world.isSolid(x, y + 1, z) {
                        open = y < 14
                        break
                    }
                    y += 1
                }
                let i = (z * width + x) * 4
                let site = world.block(x, y - 1, z)
                if open {
                    let painted = site == .paintRed || site == .paintBlue
                    pixels[i] = painted ? 230 : 205
                    pixels[i + 1] = painted ? 120 : 190
                    pixels[i + 2] = painted ? 60 : 160
                    pixels[i + 3] = 235
                } else {
                    pixels[i] = 40; pixels[i + 1] = 38; pixels[i + 2] = 36; pixels[i + 3] = 150
                }
            }
        }
        let provider = CGDataProvider(data: Data(pixels) as CFData)
        image = provider.flatMap {
            CGImage(width: width, height: depth, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: width * 4,
                    space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                    provider: $0, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
        }
    }
}

/// Circular radar that turns with the player.
struct RadarView: View {
    let map: RadarMap
    let hud: HUDModel
    var size: CGFloat = 150
    private let zoom: CGFloat = 3.2

    var body: some View {
        Canvas { context, canvasSize in
            let c = CGPoint(x: canvasSize.width / 2, y: canvasSize.height / 2)
            context.clip(to: Path(ellipseIn: CGRect(origin: .zero, size: canvasSize)))
            context.fill(Path(CGRect(origin: .zero, size: canvasSize)), with: .color(.black.opacity(0.45)))
            var rotated = context
            rotated.translateBy(x: c.x, y: c.y)
            rotated.rotate(by: .radians(Double(-hud.playerYaw)))
            rotated.scaleBy(x: zoom, y: zoom)
            rotated.translateBy(x: -CGFloat(hud.playerX), y: -CGFloat(hud.playerZ))
            if let image = map.image {
                rotated.draw(Image(decorative: image, scale: 1).interpolation(.none),
                             in: CGRect(x: 0, y: 0, width: map.width, height: map.depth))
            }
            if let hill = hud.hill {
                let r = CGFloat(hill.radius)
                let ring = Path(ellipseIn: CGRect(x: CGFloat(hill.x) - r, y: CGFloat(hill.z) - r, width: r * 2, height: r * 2))
                let color: Color = switch hill.holder {
                case .nobody: .white
                case .us: Palette.success
                case .them: Palette.danger
                case .contested: Palette.gold
                }
                rotated.fill(ring, with: .color(color.opacity(0.28)))
                rotated.stroke(ring, with: .color(color), lineWidth: 0.6)
            }
            for blip in hud.radarBlips where blip.flag {
                let color = blip.terrorist ? Palette.terrorist : Palette.counterTerrorist
                var flag = Path()
                flag.move(to: CGPoint(x: CGFloat(blip.x), y: CGFloat(blip.z) + 1.4))
                flag.addLine(to: CGPoint(x: CGFloat(blip.x), y: CGFloat(blip.z) - 1.6))
                flag.addLine(to: CGPoint(x: CGFloat(blip.x) + 1.8, y: CGFloat(blip.z) - 1))
                flag.addLine(to: CGPoint(x: CGFloat(blip.x), y: CGFloat(blip.z) - 0.4))
                rotated.fill(flag, with: .color(color))
                rotated.stroke(flag, with: .color(.white), lineWidth: 0.35)
            }
            for blip in hud.radarBlips where !blip.flag {
                let rect = CGRect(x: CGFloat(blip.x) - 0.9, y: CGFloat(blip.z) - 0.9, width: 1.8, height: 1.8)
                rotated.fill(Path(rect), with: .color(blip.terrorist ? Palette.terrorist : Palette.counterTerrorist))
            }
            // A hill out of the radar's reach shows as a marker on the rim, in its direction.
            if let hill = hud.hill {
                let dx = CGFloat(hill.x - hud.playerX) * zoom, dz = CGFloat(hill.z - hud.playerZ) * zoom
                let angle = -CGFloat(hud.playerYaw)
                let sx = dx * cos(angle) - dz * sin(angle), sz = dx * sin(angle) + dz * cos(angle)
                let rim = canvasSize.width / 2 - 7
                let length = sqrt(sx * sx + sz * sz)
                if length > rim {
                    let p = CGPoint(x: c.x + sx / length * rim, y: c.y + sz / length * rim)
                    let marker = Path(ellipseIn: CGRect(x: p.x - 4, y: p.y - 4, width: 8, height: 8))
                    context.fill(marker, with: .color(Palette.gold))
                    context.stroke(marker, with: .color(.black.opacity(0.6)), lineWidth: 1)
                }
            }
            var arrow = Path()
            arrow.move(to: CGPoint(x: c.x, y: c.y - 7))
            arrow.addLine(to: CGPoint(x: c.x + 5, y: c.y + 5))
            arrow.addLine(to: CGPoint(x: c.x, y: c.y + 2))
            arrow.addLine(to: CGPoint(x: c.x - 5, y: c.y + 5))
            arrow.closeSubpath()
            context.fill(arrow, with: .color(.white))
            context.stroke(Path(ellipseIn: CGRect(origin: .zero, size: canvasSize).insetBy(dx: 1, dy: 1)), with: .color(.white.opacity(0.3)), lineWidth: 2)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
