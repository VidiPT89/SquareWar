//
//  CrosshairView.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI

/// The aiming cross. `spread` (0...1) opens it while moving and firing when it is dynamic.
struct CrosshairView: View {
    var spread: Double = 0
    var hitMarker: Double = 0
    var headshotMarker = false
    /// Draw it dark with a light outline, over bright ground.
    var dark = false
    @Environment(AppSettings.self) private var settings

    var body: some View {
        Canvas { context, size in
            let c = CGPoint(x: size.width / 2, y: size.height / 2)
            let thickness = settings.crosshairThickness
            let length = settings.crosshairSize
            let gap = settings.crosshairGap + (settings.crosshairDynamic ? spread * 26 : 0)
            let opacity = settings.crosshairOpacity
            let color = (dark ? Color(white: 0.06) : settings.crosshairColor.color).opacity(opacity)
            let outline: Color = dark ? .white.opacity(0.6 * opacity) : .black.opacity(0.55 * opacity)
            func bar(_ rect: CGRect) {
                context.fill(Path(rect.insetBy(dx: -1, dy: -1)), with: .color(outline))
                context.fill(Path(rect), with: .color(color))
            }
            bar(CGRect(x: c.x - thickness / 2, y: c.y - gap - length, width: thickness, height: length))
            bar(CGRect(x: c.x - thickness / 2, y: c.y + gap, width: thickness, height: length))
            bar(CGRect(x: c.x - gap - length, y: c.y - thickness / 2, width: length, height: thickness))
            bar(CGRect(x: c.x + gap, y: c.y - thickness / 2, width: length, height: thickness))
            if settings.crosshairDot {
                bar(CGRect(x: c.x - thickness / 2, y: c.y - thickness / 2, width: thickness, height: thickness))
            }
            if hitMarker > 0 {
                let markerColor: Color = headshotMarker ? Palette.danger : (dark ? Color(white: 0.06) : .white)
                let r0 = 7.0, r1 = 13.0
                var p = Path()
                for (dx, dy) in [(1.0, 1.0), (-1.0, 1.0), (1.0, -1.0), (-1.0, -1.0)] {
                    p.move(to: CGPoint(x: c.x + dx * r0, y: c.y + dy * r0))
                    p.addLine(to: CGPoint(x: c.x + dx * r1, y: c.y + dy * r1))
                }
                context.stroke(p, with: .color(markerColor.opacity(hitMarker)), lineWidth: 2.5)
            }
        }
        .frame(width: 140, height: 140)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
