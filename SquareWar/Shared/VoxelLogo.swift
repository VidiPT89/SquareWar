//
//  VoxelLogo.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI

/// Layout and drawing of the "SQUARE WAR" logo, built from small cubes.
struct VoxelLogoLayout {
    struct Block {
        let column: Int
        let row: Int
        let line: Int
        let rect: CGRect
        let delay: Double
    }

    let blocks: [Block]
    let blockSize: CGFloat
    let size: CGSize

    static let lines = ["SQUARE", "WAR"]

    init(width: CGFloat) {
        let first = VoxelFont.cells(for: Self.lines[0])
        let second = VoxelFont.cells(for: Self.lines[1])
        let columns = CGFloat(first.width)
        let block = floor(width / (columns + 1))
        let lineGap = block * 2
        let secondScale: CGFloat = 1
        var result: [Block] = []
        let firstWidth = CGFloat(first.width) * block
        let secondWidth = CGFloat(second.width) * block * secondScale
        for cell in first.cells {
            let rect = CGRect(x: (width - firstWidth) / 2 + CGFloat(cell.x) * block,
                              y: CGFloat(cell.y) * block, width: block, height: block)
            let jitter = Double(Hash.unit(cell.x, cell.y, seed: 3)) * 0.12
            result.append(Block(column: cell.x, row: cell.y, line: 0, rect: rect,
                                delay: Double(cell.x) * 0.022 + Double(6 - cell.y) * 0.025 + jitter))
        }
        let top = CGFloat(VoxelFont.height) * block + lineGap
        for cell in second.cells {
            let s = block * secondScale
            let rect = CGRect(x: (width - secondWidth) / 2 + CGFloat(cell.x) * s,
                              y: top + CGFloat(cell.y) * s, width: s, height: s)
            let jitter = Double(Hash.unit(cell.x, cell.y, seed: 9)) * 0.12
            result.append(Block(column: cell.x, row: cell.y, line: 1, rect: rect,
                                delay: 0.55 + Double(cell.x) * 0.03 + Double(6 - cell.y) * 0.025 + jitter))
        }
        blocks = result
        blockSize = block
        size = CGSize(width: width, height: top + CGFloat(VoxelFont.height) * block * secondScale + block * 0.4)
    }

    /// Draws one cube: front face plus a lit top face and a shaded right face.
    static func drawCube(_ context: inout GraphicsContext, rect: CGRect, base: Color, top: Color, side: Color, outline: Color) {
        let depth = rect.width * 0.32
        let front = Path(rect.insetBy(dx: 0.5, dy: 0.5))
        var topFace = Path()
        topFace.move(to: CGPoint(x: rect.minX, y: rect.minY))
        topFace.addLine(to: CGPoint(x: rect.minX + depth, y: rect.minY - depth))
        topFace.addLine(to: CGPoint(x: rect.maxX + depth, y: rect.minY - depth))
        topFace.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        topFace.closeSubpath()
        var sideFace = Path()
        sideFace.move(to: CGPoint(x: rect.maxX, y: rect.minY))
        sideFace.addLine(to: CGPoint(x: rect.maxX + depth, y: rect.minY - depth))
        sideFace.addLine(to: CGPoint(x: rect.maxX + depth, y: rect.maxY - depth))
        sideFace.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        sideFace.closeSubpath()
        context.fill(topFace, with: .color(top))
        context.fill(sideFace, with: .color(side))
        context.fill(front, with: .color(base))
        context.stroke(front, with: .color(outline), lineWidth: max(1, rect.width * 0.06))
        let shine = CGRect(x: rect.minX + rect.width * 0.14, y: rect.minY + rect.height * 0.14, width: rect.width * 0.22, height: rect.height * 0.22)
        context.fill(Path(shine), with: .color(.white.opacity(0.22)))
    }

    /// Lower rows first and left to right, so each cube's top and side faces sit behind its neighbours.
    static func drawOrder(_ blocks: [Block]) -> [Block] {
        blocks.sorted { a, b in
            a.rect.minY != b.rect.minY ? a.rect.minY > b.rect.minY : a.rect.minX < b.rect.minX
        }
    }

    static func colors(line: Int, scheme: ColorScheme) -> (base: Color, top: Color, side: Color, outline: Color) {
        if line == 1 {
            return (Palette.amber, Palette.gold, Palette.ember, Color.black.opacity(0.35))
        }
        if scheme == .dark {
            return (Palette.sand, .white, Color(red: 0.7, green: 0.62, blue: 0.48), Color.black.opacity(0.35))
        }
        return (Color(red: 0.2, green: 0.2, blue: 0.26), Color(red: 0.38, green: 0.38, blue: 0.46), Color(red: 0.1, green: 0.1, blue: 0.14), Color.black.opacity(0.4))
    }
}

/// Static version of the logo, for the main menu.
struct VoxelLogoView: View {
    var width: CGFloat = 320
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let layout = VoxelLogoLayout(width: width)
        Canvas { context, _ in
            for block in VoxelLogoLayout.drawOrder(layout.blocks) {
                let c = VoxelLogoLayout.colors(line: block.line, scheme: scheme)
                VoxelLogoLayout.drawCube(&context, rect: block.rect.offsetBy(dx: 0, dy: layout.blockSize * 0.4), base: c.base, top: c.top, side: c.side, outline: c.outline)
            }
        }
        .frame(width: layout.size.width, height: layout.size.height + layout.blockSize * 0.4)
        .accessibilityElement()
        .accessibilityLabel(Text(verbatim: "Square War"))
    }
}
