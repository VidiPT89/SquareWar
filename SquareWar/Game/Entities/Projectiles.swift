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

/// Burning ground left by an incendiary grenade. It hurts whoever stands in it until it burns out,
/// and a smoke grenade puts it out.
struct FireZone {
    var cells: [Vec3]
    var center: Vec3
    var owner: Combatant = .player
    var age: Float = 0
    /// Time left before the next bite of damage, so hits come in steps instead of every tick.
    var bite: Float = 0

    static let lifetime: Float = 7
    static let damagePerSecond: Float = 40
    static let biteInterval: Float = 0.25

    var alive: Bool { age < Self.lifetime }

    var intensity: Float { min(1, age / 0.4) * min(1, (Self.lifetime - age) / 1.2) }

    /// Spreads over the floor around the point where the grenade burst, up and down single steps,
    /// never through walls. Empty when there is no floor close below.
    static func make(at point: Vec3, world: World, owner: Combatant) -> FireZone {
        let x = Int(floor(point.x)), z = Int(floor(point.z))
        var y = Int(floor(point.y + 0.2))
        if world.isSolid(x, y, z) { y += 1 }
        var drop = 0
        while y > 1 && !world.isSolid(x, y - 1, z) && drop < 6 { y -= 1; drop += 1 }
        func standable(_ p: BlockPos) -> Bool { !world.isSolid(p.x, p.y, p.z) && world.isSolid(p.x, p.y - 1, p.z) }
        let start = BlockPos(x, y, z)
        guard standable(start) else { return FireZone(cells: [], center: point, owner: owner) }
        var visited: Set<BlockPos> = [start]
        var queue = [start]
        var head = 0
        var cells: [Vec3] = []
        let radius: Float = 3.2
        while head < queue.count && cells.count < 30 {
            let p = queue[head]
            head += 1
            cells.append(Vec3(Float(p.x) + 0.5, Float(p.y) + 0.02, Float(p.z) + 0.5))
            for d in [BlockPos(1, 0, 0), BlockPos(-1, 0, 0), BlockPos(0, 0, 1), BlockPos(0, 0, -1)] {
                for dy in [0, 1, -1] {
                    let n = BlockPos(p.x + d.x, p.y + dy, p.z + d.z)
                    guard !visited.contains(n), standable(n),
                          simd_distance(Vec2(Float(n.x) + 0.5, Float(n.z) + 0.5), Vec2(point.x, point.z)) < radius else { continue }
                    // A step up needs head room above the current cell.
                    if dy == 1 && world.isSolid(p.x, p.y + 1, p.z) { continue }
                    visited.insert(n)
                    queue.append(n)
                    break
                }
            }
        }
        return FireZone(cells: cells, center: Vec3(point.x, Float(y), point.z), owner: owner)
    }

    /// True when feet at this point stand in the flames.
    func burns(_ feet: Vec3) -> Bool {
        cells.contains { abs($0.x - feet.x) < 0.85 && abs($0.z - feet.z) < 0.85 && feet.y > $0.y - 0.6 && feet.y < $0.y + 1.3 }
    }
}

/// A decoy grenade on the ground, firing short bursts that sound like its owner's gun.
struct DecoyBeacon {
    var position: Vec3
    var owner: Combatant
    var weapon: WeaponID
    var age: Float = 0
    var nextBurst: Float = 0.6
    var shotsLeft = 0
    var shotTimer: Float = 0
    var lastShot: Float = -10

    static let lifetime: Float = 12
    var alive: Bool { age < Self.lifetime }
}
