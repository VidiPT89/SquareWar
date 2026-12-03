//
//  AimAssist.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import GameController
import simd

/// Help for sticks and touch, which aim less finely than a mouse: over an enemy the aim slows down,
/// and while the player turns it follows that enemy a little. Never for the mouse, and never against
/// other people on the network.
extension GameSession {
    /// True when aiming with a controller or a touch screen.
    var aimsWithoutMouse: Bool {
        #if os(iOS)
        return true
        #else
        return GCController.current?.extendedGamepad != nil
        #endif
    }

    /// The closest enemy bot near the crosshair that can be seen: its angle off the crosshair and the yaw it sits at.
    func aimAssistCandidate(cone: Float = 0.09, range: Float = 70) -> (angle: Float, yaw: Float, pitch: Float)? {
        let eye = body.eyePosition
        let forward = MathX.forward(yaw: yaw, pitch: pitch)
        var best: (angle: Float, yaw: Float, pitch: Float)?
        for (i, b) in bots.enumerated() where b.alive && b.remotePeer == nil && hostile(.player, .bot(i)) {
            let chest = b.body.position + Vec3(0, b.body.crouchBlend > 0.5 ? 0.9 : 1.25, 0)
            let d = chest - eye
            let distance = simd_length(d)
            guard distance > 0.5, distance < range else { continue }
            let dir = d / distance
            let angle = acos(min(1, max(-1, simd_dot(dir, forward))))
            // Close enemies are wide on screen: allow a larger cone for them.
            let allowed = cone + 0.6 / distance
            guard angle < allowed, angle < (best?.angle ?? .greatestFiniteMagnitude) else { continue }
            let wall = VoxelRaycast.first(origin: eye, direction: dir, maxDistance: distance) { x, y, z in self.world.block(x, y, z).info.opaque }
            guard wall == nil else { continue }
            best = (angle, atan2(dir.x, -dir.z), asin(dir.y))
        }
        return best
    }

    func applyAimAssist(to look: inout Vec2, dt: Float) {
        guard settings.aimAssist, aimsWithoutMouse, zoomLevel == 0 || activeSpec.category != .sniper,
              activeSpec.category != .grenade, activeSpec.category != .objective,
              let target = aimAssistCandidate() else { return }
        // Slow down over the target.
        look *= 0.6
        // Follow it a little, only while the player is already turning or moving.
        guard simd_length(look) > 0.0001 || simd_length(moveInput) > 0.1 else { return }
        let pull = min(1, dt * 2.5)
        let yawError = atan2(sin(target.yaw - yaw), cos(target.yaw - yaw))
        look.x += yawError * pull * 0.35
        look.y += (target.pitch - pitch) * pull * 0.2
    }
}
