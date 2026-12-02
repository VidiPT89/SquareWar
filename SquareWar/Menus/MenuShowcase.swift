//
//  MenuShowcase.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import simd

/// Slow aerial orbit around Sandstone Citadel behind the main menu, with drifting dust.
final class MenuShowcase: FrameDriver {
    var world: World?
    private var time: Float = 0
    private var dust: [(Vec3, Float)] = []

    init() {
        var rng = SeededRandom(seed: 99)
        dust = (0..<90).map { _ in (Vec3(rng.range(10, 100), rng.range(7, 24), rng.range(10, 100)), rng.range(0, 6.28)) }
    }

    func frame(dt: Float, aspect: Float) -> FrameData {
        time += dt
        var frame = FrameData()
        frame.world = world
        frame.time = time
        frame.viewDistance = 320
        let center = Vec3(58, 6, 56)
        let angle = time * 0.035 + 2.2
        let radius: Float = 74
        let eye = center + Vec3(sin(angle) * radius, 38 + sin(time * 0.11) * 3, cos(angle) * radius)
        let d = simd_normalize(center - eye)
        frame.camera.position = eye
        frame.camera.yaw = atan2(d.x, -d.z)
        frame.camera.pitch = asin(d.y)
        frame.camera.fovY = 52 * .pi / 180
        if let world {
            for (base, phase) in dust {
                let p = base + Vec3(sin(time * 0.3 + phase) * 2, sin(time * 0.5 + phase * 2) * 0.6, cos(time * 0.25 + phase) * 2)
                let light = world.brightness(at: p)
                frame.translucent.append(.box(center: p, size: Vec3(repeating: 0.12), color: Vec4(1, 0.92, 0.75, 0.55), light: light))
            }
        }
        return frame
    }
}
