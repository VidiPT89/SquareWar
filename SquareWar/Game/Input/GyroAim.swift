//
//  GyroAim.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

#if os(iOS)
import CoreMotion
import simd

/// Turns the rotation of the iPhone or iPad into look movement, added on top of the touch controls.
final class GyroAim {
    private let motion = CMMotionManager()
    private var running = false

    func start() {
        guard !running, motion.isGyroAvailable else { return }
        running = true
        motion.gyroUpdateInterval = 1.0 / 60.0
        motion.startGyroUpdates()
    }

    func stop() {
        guard running else { return }
        running = false
        motion.stopGyroUpdates()
    }

    /// Look change since the last frame, in radians (yaw, pitch). The game is played in landscape,
    /// so the device's X axis turns the view up and down and its Y axis turns it sideways.
    func take() -> Vec2 {
        guard running, let rate = motion.gyroData?.rotationRate else { return .zero }
        let dt: Float = 1.0 / 60.0
        let sideways = Float(rate.x)
        let vertical = Float(rate.y)
        var v = Vec2(-sideways * dt, vertical * dt)
        if simd_length(v) < 0.0006 { v = .zero }
        return v
    }
}
#endif
