//
//  Projectiles.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import simd

/// A thrown grenade bouncing on the blocks until it goes off.
struct GrenadeProjectile {
    var kind: WeaponID
    var position: Vec3
    var velocity: Vec3
    var fuse: Float
    var age: Float = 0
    var restTime: Float = 0
    var spin = Vec3.zero
    var rotation = Vec3.zero
    var owner: Combatant = .player

    static let radius: Float = 0.08

    /// Simulates one step. Returns the bounce speed when it hits something, for the sound.
    mutating func step(dt: Float, world: World) -> Float {
        age += dt
        velocity.y -= 18 * dt
        var bounce: Float = 0
        for axis in 0..<3 {
            let move = velocity[axis] * dt
            guard move != 0 else { continue }
            var next = position
            next[axis] += move + (move > 0 ? Self.radius : -Self.radius)
            if world.isSolid(Int(floor(next.x)), Int(floor(next.y)), Int(floor(next.z))) {
                let speed = abs(velocity[axis])
                bounce = max(bounce, speed)
                velocity[axis] = -velocity[axis] * 0.42
                for other in 0..<3 where other != axis { velocity[other] *= 0.75 }
                if axis == 1 && speed < 1.2 { velocity[1] = 0 }
            } else {
                position[axis] += move
            }
        }
        let speed = simd_length(velocity)
        if speed < 0.4 { restTime += dt } else { restTime = 0 }
        rotation += spin * dt
        spin *= 0.985
        return bounce
    }

    func instances(light: Float) -> [CubeInstance] {
        let m = kind.spec.model
        let base = Mat4.translation(position) * .rotationY(rotation.y) * .rotationX(rotation.x)
        return [
            CubeInstance(model: base * .scale(Vec3(0.13, 0.15, 0.13)), color: Vec4(ColorSpace.linear(m.body), 1), light: light),
            CubeInstance(model: base * .translation(Vec3(0, 0.09, 0)) * .scale(Vec3(0.07, 0.04, 0.07)), color: Vec4(ColorSpace.linear(m.metal), 1), light: light)
        ]
    }
}

/// A smoke screen: a cluster of soft cubes filling the open space around the grenade.
struct SmokeCloud {
    var cells: [Vec3]
    var age: Float = 0
    var origin = Vec3.zero
    let lifetime: Float = 18

    var alive: Bool { age < lifetime }

    var opacity: Float {
        let fadeIn = min(1, age / 1.2)
        let fadeOut = min(1, (lifetime - age) / 3)
        return fadeIn * fadeOut
    }

    /// Flood fills air cells from the centre, so the smoke follows corridors instead of passing through walls.
    static func make(at center: Vec3, world: World) -> SmokeCloud {
        let start = BlockPos(Int(floor(center.x)), Int(floor(center.y + 0.3)), Int(floor(center.z)))
        var visited: Set<BlockPos> = [start]
        var queue = [start]
        var cells: [Vec3] = []
        var head = 0
        let maxCells = 90
        let radius: Float = 4.2
        while head < queue.count && cells.count < maxCells {
            let p = queue[head]
            head += 1
            if world.isSolid(p.x, p.y, p.z) { continue }
            cells.append(p.center)
            for d in [BlockPos(1, 0, 0), BlockPos(-1, 0, 0), BlockPos(0, 0, 1), BlockPos(0, 0, -1), BlockPos(0, 1, 0), BlockPos(0, -1, 0)] {
                let n = p + d
                guard !visited.contains(n), simd_distance(n.center, center) < radius, n.y >= start.y - 1, n.y <= start.y + 3 else { continue }
                visited.insert(n)
                queue.append(n)
            }
        }
        return SmokeCloud(cells: cells, origin: center)
    }

    /// True if the segment passes through the smoke (used for flashes and aim assist).
    func blocks(from a: Vec3, to b: Vec3) -> Bool {
        guard opacity > 0.5 else { return false }
        let d = b - a
        let len = simd_length(d)
        guard len > 0 else { return false }
        let dir = d / len
        for c in cells {
            if let t = VoxelRaycast.intersect(origin: a, direction: dir, boxMin: c - Vec3(repeating: 0.6), boxMax: c + Vec3(repeating: 0.6)), t < len { return true }
        }
        return false
    }
}

/// A weapon lying on the ground.
struct Pickup {
    var weapon: WeaponID
    var clip: Int
    var reserve: Int
    var silenced: Bool
    var position: Vec3
    var velocity: Vec3
    var yaw: Float
    var age: Float = 0
    var resting = false

    mutating func step(dt: Float, world: World) {
        age += dt
        guard !resting else { return }
        velocity.y -= 18 * dt
        var next = position + velocity * dt
        if world.isSolid(Int(floor(next.x)), Int(floor(next.y - 0.05)), Int(floor(next.z))) {
            next.y = floor(next.y - 0.05) + 1.05
            if world.block(Int(floor(next.x)), Int(floor(next.y - 0.1)), Int(floor(next.z))).info.shape == .slab { next.y -= 0.5 }
            velocity = .zero
            resting = true
        }
        if world.isSolid(Int(floor(next.x)), Int(floor(position.y)), Int(floor(position.z))) { next.x = position.x; velocity.x = 0 }
        if world.isSolid(Int(floor(position.x)), Int(floor(position.y)), Int(floor(next.z))) { next.z = position.z; velocity.z = 0 }
        position = next
    }

    func instances(light: Float, time: Float) -> [CubeInstance] {
        let base = Mat4.translation(position + Vec3(0, 0.05 + (resting ? sin(time * 2 + yaw) * 0.02 : 0), 0)) * .rotationY(yaw) * .rotationZ(.pi / 2) * .scale(Vec3(repeating: 1.4))
        return WeaponModel.boxes(for: weapon, silenced: silenced).map { b in
            CubeInstance(model: base * b.transform, color: Vec4(ColorSpace.linear(b.color), 1), light: light)
        }
    }
}
