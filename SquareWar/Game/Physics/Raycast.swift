//
//  Raycast.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import simd

/// One block a ray passes through: where it enters, through which face, and where it leaves.
nonisolated struct RayHit: Sendable {
    var block: BlockPos
    var distance: Float
    var exitDistance: Float
    /// Face normal at the entry point.
    var normal: SIMD3<Int>
    var point: Vec3
}

/// Voxel traversal (Amanatides & Woo DDA) over a grid of blocks.
nonisolated enum VoxelRaycast {
    /// Visits every solid block along the ray, nearest first, until `visit` returns false or `maxDistance` is reached.
    static func traverse(origin: Vec3, direction: Vec3, maxDistance: Float,
                         isSolid: (Int, Int, Int) -> Bool,
                         visit: (RayHit) -> Bool) {
        let dir = simd_normalize(direction)
        var x = Int(floor(origin.x)), y = Int(floor(origin.y)), z = Int(floor(origin.z))
        let stepX = dir.x > 0 ? 1 : -1, stepY = dir.y > 0 ? 1 : -1, stepZ = dir.z > 0 ? 1 : -1
        let inf = Float.greatestFiniteMagnitude
        let tDeltaX = dir.x != 0 ? abs(1 / dir.x) : inf
        let tDeltaY = dir.y != 0 ? abs(1 / dir.y) : inf
        let tDeltaZ = dir.z != 0 ? abs(1 / dir.z) : inf
        func boundary(_ p: Float, _ cell: Int, _ d: Float) -> Float {
            if d > 0 { return (Float(cell + 1) - p) / d }
            if d < 0 { return (p - Float(cell)) / -d }
            return inf
        }
        var tMaxX = boundary(origin.x, x, dir.x)
        var tMaxY = boundary(origin.y, y, dir.y)
        var tMaxZ = boundary(origin.z, z, dir.z)
        var t: Float = 0
        var normal = SIMD3<Int>(0, 0, 0)
        var steps = 0
        while t <= maxDistance && steps < 1024 {
            steps += 1
            if isSolid(x, y, z) {
                let exit = min(tMaxX, tMaxY, tMaxZ)
                let hit = RayHit(block: BlockPos(x, y, z), distance: t, exitDistance: exit, normal: normal, point: origin + dir * t)
                if !visit(hit) { return }
            }
            if tMaxX < tMaxY && tMaxX < tMaxZ {
                x += stepX; t = tMaxX; tMaxX += tDeltaX; normal = SIMD3(-stepX, 0, 0)
            } else if tMaxY < tMaxZ {
                y += stepY; t = tMaxY; tMaxY += tDeltaY; normal = SIMD3(0, -stepY, 0)
            } else {
                z += stepZ; t = tMaxZ; tMaxZ += tDeltaZ; normal = SIMD3(0, 0, -stepZ)
            }
        }
    }

    /// First solid block along a ray, if any.
    static func first(origin: Vec3, direction: Vec3, maxDistance: Float, isSolid: (Int, Int, Int) -> Bool) -> RayHit? {
        var result: RayHit?
        traverse(origin: origin, direction: direction, maxDistance: maxDistance, isSolid: isSolid) { hit in
            result = hit
            return false
        }
        return result
    }

    /// Ray against an axis-aligned box. Returns entry distance or nil.
    static func intersect(origin: Vec3, direction: Vec3, boxMin: Vec3, boxMax: Vec3) -> Float? {
        var tMin: Float = 0, tMax = Float.greatestFiniteMagnitude
        for axis in 0..<3 {
            let o = origin[axis], d = direction[axis]
            if abs(d) < 1e-8 {
                if o < boxMin[axis] || o > boxMax[axis] { return nil }
            } else {
                var t1 = (boxMin[axis] - o) / d
                var t2 = (boxMax[axis] - o) / d
                if t1 > t2 { swap(&t1, &t2) }
                tMin = max(tMin, t1)
                tMax = min(tMax, t2)
                if tMin > tMax { return nil }
            }
        }
        return tMin
    }
}

extension World {
    /// True when nothing opaque stands between two points (glass and leaves let sight through).
    func lineOfSight(from a: Vec3, to b: Vec3) -> Bool {
        let d = b - a
        let length = simd_length(d)
        guard length > 0.01 else { return true }
        let hit = VoxelRaycast.first(origin: a, direction: d, maxDistance: length) { x, y, z in
            let info = self.block(x, y, z).info
            return info.solid && !info.translucent && !info.cutout
        }
        return hit == nil
    }
}
