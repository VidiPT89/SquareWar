//
//  WeaponModel.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI
import simd

/// One box of a weapon model. Weapon space: grip at the origin, barrel along -Z, Y up.
nonisolated struct ModelBox: Sendable {
    enum Part: Sendable { case body, magazine, slide, blade, lens, arm, hand, glove }
    var center: Vec3
    var size: Vec3
    var color: Vec3
    var part: Part = .body
    var yaw: Float = 0
    var pitch: Float = 0

    var transform: Mat4 {
        var m = Mat4.translation(center)
        if yaw != 0 { m = m * .rotationY(yaw) }
        if pitch != 0 { m = m * .rotationX(pitch) }
        return m * .scale(size)
    }
}

/// Builds voxel weapon models from their style, for the hand, the ground and the menu icons.
nonisolated enum WeaponModel {
    static func boxes(for id: WeaponID, silenced: Bool = false) -> [ModelBox] {
        let spec = id.spec
        let m = spec.model
        switch spec.category {
        case .knife: return knife(m)
        case .grenade: return grenade(m)
        case .objective: return bomb(m)
        case .pistol: return pistol(m, silenced: silenced)
        default: return longGun(spec, m, silenced: silenced)
        }
    }

    /// Tip of the barrel in weapon space, where the muzzle flash appears.
    static func muzzle(for id: WeaponID, silenced: Bool = false) -> Vec3 {
        let boxes = boxes(for: id, silenced: silenced)
        let front = boxes.filter { $0.part != .arm && $0.part != .hand }.min { ($0.center.z - $0.size.z / 2) < ($1.center.z - $1.size.z / 2) }
        guard let front else { return Vec3(0, 0.05, -0.5) }
        return Vec3(front.center.x, front.center.y, front.center.z - front.size.z / 2)
    }

    private static func knife(_ m: ModelStyle) -> [ModelBox] {
        [
            ModelBox(center: Vec3(0, 0, 0.02), size: Vec3(0.032, 0.036, 0.11), color: Vec3(0.12, 0.12, 0.13)),
            ModelBox(center: Vec3(0, 0, -0.04), size: Vec3(0.06, 0.016, 0.014), color: Vec3(0.3, 0.3, 0.32)),
            ModelBox(center: Vec3(0, 0.004, -0.13), size: Vec3(0.008, 0.036, 0.16), color: m.body, part: .blade),
            ModelBox(center: Vec3(0, 0.012, -0.22), size: Vec3(0.007, 0.02, 0.03), color: m.body * 1.1, part: .blade)
        ]
    }

    private static func bomb(_ m: ModelStyle) -> [ModelBox] {
        [
            ModelBox(center: Vec3(0, 0.03, -0.04), size: Vec3(0.16, 0.08, 0.2), color: m.body),
            ModelBox(center: Vec3(0, 0.075, -0.07), size: Vec3(0.09, 0.012, 0.07), color: Vec3(0.12, 0.14, 0.12)),
            ModelBox(center: Vec3(0, 0.083, -0.07), size: Vec3(0.06, 0.004, 0.035), color: Vec3(0.3, 0.9, 0.35), part: .lens),
            ModelBox(center: Vec3(-0.05, 0.075, 0.02), size: Vec3(0.02, 0.012, 0.06), color: m.accent),
            ModelBox(center: Vec3(0.05, 0.075, 0.02), size: Vec3(0.02, 0.012, 0.06), color: Vec3(0.2, 0.35, 0.75))
        ]
    }

    private static func grenade(_ m: ModelStyle) -> [ModelBox] {
        [
            ModelBox(center: Vec3(0, 0.02, 0), size: Vec3(0.075, 0.085, 0.075), color: m.body),
            ModelBox(center: Vec3(0, 0.02, 0), size: Vec3(0.08, 0.02, 0.08), color: m.accent),
            ModelBox(center: Vec3(0, 0.075, 0), size: Vec3(0.04, 0.026, 0.04), color: m.metal),
            ModelBox(center: Vec3(0.03, 0.05, 0), size: Vec3(0.014, 0.07, 0.018), color: m.metal),
            ModelBox(center: Vec3(-0.03, 0.085, 0), size: Vec3(0.03, 0.03, 0.006), color: Vec3(0.8, 0.75, 0.3))
        ]
    }

    private static func pistol(_ m: ModelStyle, silenced: Bool) -> [ModelBox] {
        var b: [ModelBox] = []
        let len = m.length
        b.append(ModelBox(center: Vec3(0, 0.045, -len / 2 + 0.05), size: Vec3(0.04, 0.042, len), color: m.body, part: .slide))
        b.append(ModelBox(center: Vec3(0, 0.012, -len / 2 + 0.06), size: Vec3(0.036, 0.03, len * 0.85), color: m.metal))
        b.append(ModelBox(center: Vec3(0, -0.04, 0.025), size: Vec3(0.036, 0.11, 0.055), color: m.accent, pitch: 0.2))
        b.append(ModelBox(center: Vec3(0, -0.005, -0.03), size: Vec3(0.01, 0.03, 0.04), color: m.metal))
        b.append(ModelBox(center: Vec3(0, 0.072, -len + 0.06), size: Vec3(0.008, 0.012, 0.012), color: m.metal))
        // Rear sight notch, hammer, slide serrations, ejection port and grip panels.
        for x: Float in [-0.011, 0.011] {
            b.append(ModelBox(center: Vec3(x, 0.071, 0.035), size: Vec3(0.008, 0.01, 0.01), color: m.metal * 0.7))
        }
        b.append(ModelBox(center: Vec3(0, 0.05, 0.058), size: Vec3(0.012, 0.016, 0.014), color: m.metal * 0.8))
        for (i, x) in [Float(-0.0205), 0.0205].enumerated() {
            for k in 0..<3 {
                b.append(ModelBox(center: Vec3(x, 0.048, 0.03 - Float(k) * 0.013), size: Vec3(0.002, 0.03, 0.005), color: m.body * 0.55))
            }
            b.append(ModelBox(center: Vec3(x * 0.95, -0.04, 0.025), size: Vec3(0.002, 0.08, 0.04), color: m.accent * (i == 0 ? 1.25 : 1.35), pitch: 0.2))
        }
        b.append(ModelBox(center: Vec3(0.0205, 0.052, -len * 0.32), size: Vec3(0.002, 0.016, min(0.05, len * 0.3)), color: m.metal * 0.4))
        if silenced || m.silencerLength > 0 {
            let length = max(m.silencerLength, 0.14)
            b.append(ModelBox(center: Vec3(0, 0.045, -len + 0.05 - length / 2), size: Vec3(0.034, 0.034, length), color: Vec3(0.1, 0.1, 0.11)))
        }
        return b
    }

    private static func longGun(_ spec: WeaponSpec, _ m: ModelStyle, silenced: Bool) -> [ModelBox] {
        var b: [ModelBox] = []
        let L = m.length, h = m.height
        let rear: Float = m.bullpup ? 0.2 : 0.1
        let receiverLength = L * (m.bullpup ? 0.62 : 0.46)
        let receiverFront = rear - receiverLength
        let y: Float = 0.055
        b.append(ModelBox(center: Vec3(0, y, rear - receiverLength / 2), size: Vec3(0.06, h, receiverLength), color: m.metal))
        b.append(ModelBox(center: Vec3(0, y + h / 2 + 0.006, rear - receiverLength / 2), size: Vec3(0.03, 0.012, receiverLength * 0.8), color: m.metal * 0.8))
        let guardLength = L * (m.bullpup ? 0.16 : 0.24)
        let guardFront = receiverFront - guardLength
        b.append(ModelBox(center: Vec3(0, y - 0.004, receiverFront - guardLength / 2), size: Vec3(0.056, h * 0.82, guardLength), color: m.accent))
        let barrelFront = guardFront - m.barrel
        b.append(ModelBox(center: Vec3(0, y + 0.012, guardFront - m.barrel / 2), size: Vec3(0.022, 0.022, m.barrel), color: m.metal))
        b.append(ModelBox(center: Vec3(0, y + 0.038, guardFront - m.barrel * 0.7), size: Vec3(0.01, 0.03, 0.012), color: m.metal))
        if silenced || m.silencerLength > 0 {
            let length = max(m.silencerLength, 0.16)
            b.append(ModelBox(center: Vec3(0, y + 0.012, barrelFront - length / 2), size: Vec3(0.038, 0.038, length), color: Vec3(0.1, 0.1, 0.11)))
        } else {
            b.append(ModelBox(center: Vec3(0, y + 0.012, barrelFront - 0.015), size: Vec3(0.03, 0.03, 0.03), color: m.metal * 0.7))
        }
        if m.stock > 0 {
            b.append(ModelBox(center: Vec3(0, y - 0.01, rear + m.stock / 2), size: Vec3(0.05, h * 1.05, m.stock), color: m.body))
            b.append(ModelBox(center: Vec3(0, y - 0.02, rear + m.stock), size: Vec3(0.052, h * 1.25, 0.025), color: m.body * 0.7))
        }
        b.append(ModelBox(center: Vec3(0, -0.035, 0.02), size: Vec3(0.04, 0.11, 0.05), color: Vec3(0.11, 0.11, 0.12), pitch: 0.25))
        // Ejection port, charging handle, trigger and guard, and vents along the handguard.
        b.append(ModelBox(center: Vec3(0.031, y + h * 0.08, rear - receiverLength * 0.36), size: Vec3(0.002, h * 0.42, min(0.07, receiverLength * 0.3)), color: m.metal * 0.4))
        b.append(ModelBox(center: Vec3(0.036, y + h * 0.18, rear - receiverLength * 0.6), size: Vec3(0.014, 0.012, 0.022), color: m.metal * 1.25))
        b.append(ModelBox(center: Vec3(0, y - h / 2 - 0.012, -0.035), size: Vec3(0.008, 0.024, 0.008), color: m.metal * 0.8))
        b.append(ModelBox(center: Vec3(0, y - h / 2 - 0.026, -0.035), size: Vec3(0.012, 0.004, 0.05), color: Vec3(0.11, 0.11, 0.12)))
        if guardLength > 0.09 {
            for x: Float in [-0.0285, 0.0285] {
                for k in 0..<3 {
                    let z = receiverFront - guardLength * (0.25 + Float(k) * 0.25)
                    b.append(ModelBox(center: Vec3(x, y, z), size: Vec3(0.002, h * 0.28, 0.018), color: m.accent * 0.5))
                }
            }
        }
        if m.magazine > 0 {
            let magZ = m.bullpup ? rear - 0.06 : receiverFront + receiverLength * 0.38
            b.append(ModelBox(center: Vec3(0, y - h / 2 - m.magazine / 2 + 0.01, magZ), size: Vec3(0.042, m.magazine, 0.06), color: Vec3(0.12, 0.12, 0.13), part: .magazine,
                              pitch: m.curvedMag ? -0.3 : 0))
        }
        if m.box {
            b.append(ModelBox(center: Vec3(-0.02, y - h / 2 - 0.05, receiverFront + receiverLength * 0.45), size: Vec3(0.1, 0.1, 0.13), color: m.accent, part: .magazine))
        }
        if m.pump {
            b.append(ModelBox(center: Vec3(0, y - 0.035, guardFront + 0.02), size: Vec3(0.05, 0.04, 0.16), color: m.accent * 1.4))
            b.append(ModelBox(center: Vec3(0, y - 0.012, guardFront - m.barrel / 2), size: Vec3(0.022, 0.022, m.barrel * 0.9), color: m.metal * 0.8))
        }
        if m.scope {
            let sy = y + h / 2 + 0.042
            let sz = rear - receiverLength * 0.5
            b.append(ModelBox(center: Vec3(0, sy, sz), size: Vec3(0.044, 0.044, 0.22), color: Vec3(0.1, 0.1, 0.11)))
            b.append(ModelBox(center: Vec3(0, sy, sz - 0.12), size: Vec3(0.056, 0.056, 0.03), color: Vec3(0.1, 0.1, 0.11)))
            b.append(ModelBox(center: Vec3(0, sy, sz - 0.136), size: Vec3(0.04, 0.04, 0.004), color: Vec3(0.3, 0.6, 0.9), part: .lens))
            b.append(ModelBox(center: Vec3(0, y + h / 2 + 0.014, sz), size: Vec3(0.02, 0.022, 0.06), color: m.metal))
        } else if spec.category == .rifle || spec.category == .smg {
            b.append(ModelBox(center: Vec3(0, y + h / 2 + 0.02, rear - 0.03), size: Vec3(0.03, 0.026, 0.03), color: m.metal))
        }
        return b
    }

    /// Hands and sleeves holding the weapon in first person.
    static func arms(for id: WeaponID, sleeve: Vec3, glove: Vec3) -> [ModelBox] {
        let spec = id.spec
        var b: [ModelBox] = []
        b.append(ModelBox(center: Vec3(0.005, -0.05, 0.035), size: Vec3(0.07, 0.075, 0.08), color: glove, part: .hand))
        b.append(ModelBox(center: Vec3(0.04, -0.1, 0.2), size: Vec3(0.085, 0.09, 0.3), color: sleeve, part: .arm, yaw: -0.2, pitch: 0.3))
        switch spec.category {
        case .knife, .grenade:
            break
        case .pistol:
            if spec.model.dual {
                b.append(ModelBox(center: Vec3(-0.3, -0.05, 0.035), size: Vec3(0.07, 0.075, 0.08), color: glove, part: .hand))
                b.append(ModelBox(center: Vec3(-0.33, -0.1, 0.2), size: Vec3(0.085, 0.09, 0.3), color: sleeve, part: .arm, yaw: 0.2, pitch: 0.3))
            } else {
                b.append(ModelBox(center: Vec3(-0.035, -0.055, 0.02), size: Vec3(0.06, 0.07, 0.08), color: glove, part: .hand, yaw: 0.3))
                b.append(ModelBox(center: Vec3(-0.11, -0.11, 0.18), size: Vec3(0.085, 0.09, 0.3), color: sleeve, part: .arm, yaw: 0.45, pitch: 0.3))
            }
        default:
            let m = spec.model
            let rear: Float = m.bullpup ? 0.2 : 0.1
            let receiverLength = m.length * (m.bullpup ? 0.62 : 0.46)
            let guardZ = rear - receiverLength - m.length * (m.bullpup ? 0.08 : 0.12)
            b.append(ModelBox(center: Vec3(-0.01, 0.02, guardZ), size: Vec3(0.075, 0.06, 0.09), color: glove, part: .hand))
            b.append(ModelBox(center: Vec3(-0.12, -0.08, guardZ + 0.17), size: Vec3(0.085, 0.09, 0.34), color: sleeve, part: .arm, yaw: 0.55, pitch: 0.35))
        }
        return b
    }
}

/// Side view of a weapon drawn from its boxes, for the HUD and the buy menu.
struct WeaponIconView: View {
    let id: WeaponID
    var tint: Color?

    var body: some View {
        Canvas { context, size in
            let boxes = WeaponModel.boxes(for: id)
            guard !boxes.isEmpty else { return }
            var minX = Float.greatestFiniteMagnitude, maxX = -Float.greatestFiniteMagnitude
            var minY = Float.greatestFiniteMagnitude, maxY = -Float.greatestFiniteMagnitude
            for b in boxes {
                minX = min(minX, -b.center.z - b.size.z / 2); maxX = max(maxX, -b.center.z + b.size.z / 2)
                minY = min(minY, -b.center.y - b.size.y / 2); maxY = max(maxY, -b.center.y + b.size.y / 2)
            }
            let w = CGFloat(maxX - minX), h = CGFloat(maxY - minY)
            let scale = min(size.width / max(w, 0.01), size.height / max(h, 0.01)) * 0.92
            let ox = (size.width - w * scale) / 2, oy = (size.height - h * scale) / 2
            for b in boxes {
                let x = CGFloat(-b.center.z - b.size.z / 2 - minX) * scale + ox
                let y = CGFloat(-b.center.y - b.size.y / 2 - minY) * scale + oy
                let rect = CGRect(x: x, y: y, width: CGFloat(b.size.z) * scale, height: CGFloat(b.size.y) * scale)
                let c = b.color
                let color = tint ?? Color(red: Double(min(1, c.x * 1.5 + 0.15)), green: Double(min(1, c.y * 1.5 + 0.15)), blue: Double(min(1, c.z * 1.5 + 0.15)))
                var path = Path(rect)
                if b.pitch != 0 {
                    let center = CGPoint(x: rect.midX, y: rect.midY)
                    path = path.applying(CGAffineTransform(translationX: -center.x, y: -center.y).rotated(by: CGFloat(b.pitch)).translatedBy(x: 0, y: 0))
                        .applying(CGAffineTransform(translationX: center.x, y: center.y))
                }
                context.fill(path, with: .color(color))
            }
        }
        .accessibilityHidden(true)
    }
}
