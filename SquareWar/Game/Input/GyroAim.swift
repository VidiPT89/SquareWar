//
//  GyroAim.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

#if os(iOS)
import CoreMotion
import simd
import UIKit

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

    /// Look change over `dt` seconds, in radians (yaw, pitch). The game is played in landscape, so the device's
    /// X axis stands upright and turns the view sideways, and its Y axis turns it up and down.
    /// The time is the frame's: at 120 or 30 frames a second the view turns as fast as at 60.
    func take(dt: Float) -> Vec2 {
        guard running, let rate = motion.gyroData?.rotationRate else { return .zero }
        // Turned the other way round, both axes point the other way.
        let flip: Float = interfaceOrientation == .landscapeLeft ? -1 : 1
        let sideways = Float(rate.x) * flip
        let vertical = Float(rate.y) * flip
        var v = Vec2(-sideways * dt, vertical * dt)
        if simd_length(v) < 0.036 * dt { v = .zero }
        return v
    }

    private var interfaceOrientation: UIInterfaceOrientation {
        let scene = UIApplication.shared.connectedScenes.first { $0.activationState == .foregroundActive } as? UIWindowScene
        return scene?.effectiveGeometry.interfaceOrientation ?? .landscapeRight
    }
}
#endif
