//
//  ChunkMesher.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation

/// One vertex of the world mesh, laid out exactly like `WorldVertex` in Shaders.metal (28 bytes).
nonisolated struct WorldVertex: Sendable {
    var x: Float, y: Float, z: Float
    var u: Float, v: Float
    /// Texture layer, face normal index, ambient occlusion level (0...3), flags (1 = emissive, 2 = cutout).
    var layer: UInt8, normal: UInt8, ao: UInt8, flags: UInt8
    /// Smooth sunlight and lamp light, 0...255.
    var sky: UInt8, lamp: UInt8, pad0: UInt8 = 0, pad1: UInt8 = 0
}

nonisolated struct ChunkMeshData: Sendable {
    var opaqueVertices: [WorldVertex] = []
    var opaqueIndices: [UInt32] = []
    var translucentVertices: [WorldVertex] = []
    var translucentIndices: [UInt32] = []

    var isEmpty: Bool { opaqueIndices.isEmpty && translucentIndices.isEmpty }
}

/// Builds chunk meshes with hidden face removal, per-vertex ambient occlusion and smooth lighting.
nonisolated enum ChunkMesher {
    private struct Face {
        let normal: (Int, Int, Int)
        let origin: (Float, Float, Float)
        let right: (Int, Int, Int)
        let up: (Int, Int, Int)
    }

    // +X, -X, +Y, -Y, +Z, -Z. Corners go counter-clockwise seen from outside.
    private static let faces: [Face] = [
        Face(normal: (1, 0, 0), origin: (1, 0, 1), right: (0, 0, -1), up: (0, 1, 0)),
        Face(normal: (-1, 0, 0), origin: (0, 0, 0), right: (0, 0, 1), up: (0, 1, 0)),
        Face(normal: (0, 1, 0), origin: (0, 1, 1), right: (1, 0, 0), up: (0, 0, -1)),
        Face(normal: (0, -1, 0), origin: (1, 0, 1), right: (-1, 0, 0), up: (0, 0, -1)),
        Face(normal: (0, 0, 1), origin: (0, 0, 1), right: (1, 0, 0), up: (0, 1, 0)),
        Face(normal: (0, 0, -1), origin: (1, 0, 0), right: (-1, 0, 0), up: (0, 1, 0))
    ]

    private static let infos = BlockInfo.table

    static func mesh(world: VoxelGrid, chunk: BlockPos) -> ChunkMeshData {
        var data = ChunkMeshData()
        let cs = VoxelGrid.chunkSize
        let x0 = chunk.x * cs, y0 = chunk.y * cs, z0 = chunk.z * cs
        for y in y0..<min(y0 + cs, world.sizeY) {
            for z in z0..<min(z0 + cs, world.sizeZ) {
                for x in x0..<min(x0 + cs, world.sizeX) {
                    let raw = world.blocks[world.index(x, y, z)]
                    if raw == 0 { continue }
                    let info = infos[Int(raw)]
                    for (f, face) in faces.enumerated() {
                        let nx = x + face.normal.0, ny = y + face.normal.1, nz = z + face.normal.2
                        let neighbourRaw = world.rawBlock(nx, ny, nz)
                        guard isVisible(info: info, raw: raw, face: f, neighbour: neighbourRaw) else { continue }
                        emit(world: world, x: x, y: y, z: z, info: info, faceIndex: f, face: face, data: &data)
                    }
                }
            }
        }
        return data
    }

    private static func isVisible(info: BlockInfo, raw: UInt8, face: Int, neighbour: UInt8) -> Bool {
        let n = infos[Int(neighbour)]
        if neighbour == 0 { return true }
        // A slab above covers the top face below it.
        if face == 2 && n.shape == .slab { return info.shape == .full ? false : true }
        if info.shape == .slab {
            if face == 2 { return true }
            if face == 3 { return !n.opaque }
            return !(n.opaque && n.shape == .full)
        }
        if info.translucent { return neighbour != raw && !n.opaque }
        if info.cutout { return !n.opaque }
        return !n.opaque
    }

    private static func occludes(_ world: VoxelGrid, _ x: Int, _ y: Int, _ z: Int) -> Bool {
        let i = infos[Int(world.rawBlock(x, y, z))]
        return i.opaque && i.shape == .full
    }

    // swiftlint:disable:next function_parameter_count
    private static func emit(world: VoxelGrid, x: Int, y: Int, z: Int, info: BlockInfo, faceIndex: Int, face: Face, data: inout ChunkMeshData) {
        let texture: Texture = faceIndex == 2 ? info.top : (faceIndex == 3 ? info.bottom : info.side)
        let slab = info.shape == .slab
        let height: Float = slab ? 0.5 : 1
        let nx = x + face.normal.0, ny = y + face.normal.1, nz = z + face.normal.2
        var corners: [WorldVertex] = []
        corners.reserveCapacity(4)
        var aoValues = [Int](repeating: 3, count: 4)
        let cornerAB = [(0, 0), (1, 0), (1, 1), (0, 1)]
        let uvs: [(Float, Float)] = [(0, 1), (1, 1), (1, 0), (0, 0)]
        // For slab side faces the light/AO neighbourhood is the same layer.
        for (k, ab) in cornerAB.enumerated() {
            let a = ab.0, b = ab.1
            let sr = a == 0 ? -1 : 1, su = b == 0 ? -1 : 1
            let s1 = (nx + face.right.0 * sr, ny + face.right.1 * sr, nz + face.right.2 * sr)
            let s2 = (nx + face.up.0 * su, ny + face.up.1 * su, nz + face.up.2 * su)
            let c = (nx + face.right.0 * sr + face.up.0 * su, ny + face.right.1 * sr + face.up.1 * su, nz + face.right.2 * sr + face.up.2 * su)
            let o1 = occludes(world, s1.0, s1.1, s1.2)
            let o2 = occludes(world, s2.0, s2.1, s2.2)
            let oc = occludes(world, c.0, c.1, c.2)
            let ao = (o1 && o2) ? 0 : 3 - ((o1 ? 1 : 0) + (o2 ? 1 : 0) + (oc ? 1 : 0))
            aoValues[k] = ao
            // Smooth light: average of the open cells around this corner.
            var skySum = 0, lampSum = 0, samples = 0
            let base = world.light(nx, ny, nz)
            skySum += Int(base.sky); lampSum += Int(base.lamp); samples += 1
            if !o1 { let l = world.light(s1.0, s1.1, s1.2); skySum += Int(l.sky); lampSum += Int(l.lamp); samples += 1 }
            if !o2 { let l = world.light(s2.0, s2.1, s2.2); skySum += Int(l.sky); lampSum += Int(l.lamp); samples += 1 }
            if !oc && !(o1 && o2) { let l = world.light(c.0, c.1, c.2); skySum += Int(l.sky); lampSum += Int(l.lamp); samples += 1 }
            if slab || info.emission > 0 {
                let own = world.light(x, y, z)
                skySum = max(skySum, Int(own.sky) * samples)
                lampSum = max(lampSum, Int(own.lamp) * samples)
            }
            let px = Float(x) + face.origin.0 + Float(face.right.0 * a + face.up.0 * b)
            var py = Float(y) + face.origin.1 + Float(face.right.1 * a + face.up.1 * b)
            let pz = Float(z) + face.origin.2 + Float(face.right.2 * a + face.up.2 * b)
            var v = uvs[k].1
            if slab {
                // Squash the vertical extent to half a block.
                let localY = py - Float(y)
                py = Float(y) + localY * height
                if face.up.1 != 0 { v = b == 0 ? 1 : 0.5 }
            }
            let flags: UInt8 = (texture.isEmissive ? 1 : 0) | (info.cutout ? 2 : 0)
            corners.append(WorldVertex(x: px, y: py, z: pz, u: uvs[k].0, v: v,
                                       layer: texture.rawValue, normal: UInt8(faceIndex), ao: UInt8(ao), flags: flags,
                                       sky: UInt8(min(255, skySum * 17 / samples)),
                                       lamp: UInt8(min(255, (texture.isEmissive ? 15 * samples : lampSum) * 17 / samples))))
        }
        let flip = aoValues[0] + aoValues[2] < aoValues[1] + aoValues[3]
        let order: [UInt32] = flip ? [1, 2, 3, 1, 3, 0] : [0, 1, 2, 0, 2, 3]
        if info.translucent {
            let base = UInt32(data.translucentVertices.count)
            data.translucentVertices.append(contentsOf: corners)
            data.translucentIndices.append(contentsOf: order.map { $0 + base })
        } else {
            let base = UInt32(data.opaqueVertices.count)
            data.opaqueVertices.append(contentsOf: corners)
            data.opaqueIndices.append(contentsOf: order.map { $0 + base })
        }
    }
}
