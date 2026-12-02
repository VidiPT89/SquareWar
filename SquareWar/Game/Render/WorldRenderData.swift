//
//  WorldRenderData.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Metal

/// GPU buffers of one chunk.
struct ChunkGPU {
    var opaqueVertices: MTLBuffer?
    var opaqueIndices: MTLBuffer?
    var opaqueCount = 0
    var translucentVertices: MTLBuffer?
    var translucentIndices: MTLBuffer?
    var translucentCount = 0
    var minCorner: Vec3
    var maxCorner: Vec3
}

/// The meshed world on the GPU, kept in step with the blocks that change during play.
final class WorldRenderData {
    let device: MTLDevice
    private(set) var chunks: [BlockPos: ChunkGPU] = [:]
    private(set) var isReady = false
    private weak var world: World?

    init(device: MTLDevice, world: World) {
        self.device = device
        self.world = world
    }

    /// Meshes every chunk on background threads, then uploads them.
    func buildAll() async {
        guard let world else { return }
        let grid = world.grid
        var positions: [BlockPos] = []
        for cy in 0..<world.chunksY { for cz in 0..<world.chunksZ { for cx in 0..<world.chunksX { positions.append(BlockPos(cx, cy, cz)) } } }
        let results = await withTaskGroup(of: (BlockPos, ChunkMeshData).self) { group in
            for p in positions {
                group.addTask { (p, ChunkMesher.mesh(world: grid, chunk: p)) }
            }
            var out: [(BlockPos, ChunkMeshData)] = []
            for await r in group { out.append(r) }
            return out
        }
        for (p, data) in results { upload(p, data) }
        world.dirtyChunks.removeAll()
        isReady = true
    }

    /// Rebuilds chunks touched by broken glass or crates.
    func refreshDirty() {
        guard let world, !world.dirtyChunks.isEmpty else { return }
        let grid = world.grid
        for p in world.dirtyChunks { upload(p, ChunkMesher.mesh(world: grid, chunk: p)) }
        world.dirtyChunks.removeAll()
    }

    private func upload(_ p: BlockPos, _ data: ChunkMeshData) {
        let cs = Float(World.chunkSize)
        var gpu = ChunkGPU(minCorner: Vec3(Float(p.x), Float(p.y), Float(p.z)) * cs,
                           maxCorner: Vec3(Float(p.x + 1), Float(p.y + 1), Float(p.z + 1)) * cs)
        if !data.opaqueIndices.isEmpty {
            gpu.opaqueVertices = device.makeBuffer(bytes: data.opaqueVertices, length: data.opaqueVertices.count * MemoryLayout<WorldVertex>.stride)
            gpu.opaqueIndices = device.makeBuffer(bytes: data.opaqueIndices, length: data.opaqueIndices.count * 4)
            gpu.opaqueCount = data.opaqueIndices.count
        }
        if !data.translucentIndices.isEmpty {
            gpu.translucentVertices = device.makeBuffer(bytes: data.translucentVertices, length: data.translucentVertices.count * MemoryLayout<WorldVertex>.stride)
            gpu.translucentIndices = device.makeBuffer(bytes: data.translucentIndices, length: data.translucentIndices.count * 4)
            gpu.translucentCount = data.translucentIndices.count
        }
        if data.isEmpty { chunks[p] = nil } else { chunks[p] = gpu }
    }
}
