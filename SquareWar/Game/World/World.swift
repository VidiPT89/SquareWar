//
//  World.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import simd

nonisolated struct BlockPos: Hashable, Sendable {
    var x: Int, y: Int, z: Int

    init(_ x: Int, _ y: Int, _ z: Int) { self.x = x; self.y = y; self.z = z }

    var center: Vec3 { Vec3(Float(x) + 0.5, Float(y) + 0.5, Float(z) + 0.5) }

    static func + (a: BlockPos, b: BlockPos) -> BlockPos { BlockPos(a.x + b.x, a.y + b.y, a.z + b.z) }
}

nonisolated enum Team: String, Sendable, Codable { case terrorist, counterTerrorist }

nonisolated struct SpawnPoint: Sendable {
    var position: Vec3
    var yaw: Float
}

/// Named area used by the radar and the location callout ("Long A", "Mid").
nonisolated struct MapZone: Sendable {
    var key: String
    var minX: Int, minZ: Int, maxX: Int, maxZ: Int

    func contains(_ p: Vec3) -> Bool {
        p.x >= Float(minX) && p.x < Float(maxX + 1) && p.z >= Float(minZ) && p.z < Float(maxZ + 1)
    }
}

nonisolated struct BombSite: Sendable {
    var label: String
    var center: Vec3
    var radius: Float
}

/// Where a training dummy stands and how it moves.
nonisolated struct DummySpot: Sendable {
    enum Motion: Sendable { case still, strafe(Float), crouch }
    var position: Vec3
    var yaw: Float
    var motion: Motion
    var armored: Bool
}

/// A place where bots throw a grenade on their way: standing near `from`, they aim at `target`.
nonisolated struct GrenadeSpot: Sendable {
    var team: Team
    var from: Vec3
    var radius: Float
    var target: Vec3
    var kind: WeaponID
}

/// Look of the sky for a map.
nonisolated struct SkyStyle: Sendable {
    var zenith: Vec3
    var horizon: Vec3
    var sunColor: Vec3
    var sunDirection: Vec3
    var ambient: Float
    var cloudiness: Float
}

/// The raw voxel data and light of a map. A value type, so a copy can be meshed on other threads.
nonisolated struct VoxelGrid: Sendable {
    static let chunkSize = 16

    let sizeX: Int, sizeY: Int, sizeZ: Int
    var blocks: [UInt8]
    var skyLight: [UInt8]
    var lampLight: [UInt8]

    init(sizeX: Int, sizeY: Int, sizeZ: Int) {
        self.sizeX = sizeX
        self.sizeY = sizeY
        self.sizeZ = sizeZ
        let count = sizeX * sizeY * sizeZ
        blocks = [UInt8](repeating: 0, count: count)
        skyLight = [UInt8](repeating: 15, count: count)
        lampLight = [UInt8](repeating: 0, count: count)
    }

    @inline(__always) func inBounds(_ x: Int, _ y: Int, _ z: Int) -> Bool {
        x >= 0 && y >= 0 && z >= 0 && x < sizeX && y < sizeY && z < sizeZ
    }

    @inline(__always) func index(_ x: Int, _ y: Int, _ z: Int) -> Int { (y * sizeZ + z) * sizeX + x }

    mutating func set(_ x: Int, _ y: Int, _ z: Int, _ block: Block) {
        guard inBounds(x, y, z) else { return }
        blocks[index(x, y, z)] = block.rawValue
    }

    /// Outside the map: solid below and around it (an invisible wall), air above.
    @inline(__always) func rawBlock(_ x: Int, _ y: Int, _ z: Int) -> UInt8 {
        if y >= sizeY { return 0 }
        if !inBounds(x, y, z) { return Block.bedrock.rawValue }
        return blocks[index(x, y, z)]
    }

    @inline(__always) func light(_ x: Int, _ y: Int, _ z: Int) -> (sky: UInt8, lamp: UInt8) {
        if y >= sizeY { return (15, 0) }
        if !inBounds(x, y, z) { return (0, 0) }
        let i = index(x, y, z)
        return (skyLight[i], lampLight[i])
    }

    /// Sunlight falls straight down and spreads sideways; lamps spread light around them.
    mutating func computeLighting() {
        let count = blocks.count
        skyLight = [UInt8](repeating: 0, count: count)
        lampLight = [UInt8](repeating: 0, count: count)
        let transparent: [Bool] = Block.allCases.map { $0.info.lightTransparent || !$0.info.opaque }
        var queue: [Int32] = []
        queue.reserveCapacity(count / 4)
        for z in 0..<sizeZ {
            for x in 0..<sizeX {
                var y = sizeY - 1
                while y >= 0 {
                    let i = index(x, y, z)
                    if !transparent[Int(blocks[i])] { break }
                    skyLight[i] = 15
                    y -= 1
                }
            }
        }
        for z in 0..<sizeZ {
            for y in 0..<sizeY {
                for x in 0..<sizeX {
                    let i = index(x, y, z)
                    guard skyLight[i] == 15 else { continue }
                    if hasDarkNeighbour(x, y, z, transparent: transparent) { queue.append(Int32(i)) }
                }
            }
        }
        skyLight = Self.propagate(skyLight, queue: queue, transparent: transparent, grid: self)
        queue.removeAll(keepingCapacity: true)
        for i in 0..<count {
            let e = Block(rawValue: blocks[i])?.info.emission ?? 0
            if e > 0 {
                lampLight[i] = e
                queue.append(Int32(i))
            }
        }
        lampLight = Self.propagate(lampLight, queue: queue, transparent: transparent, grid: self)
    }

    private func hasDarkNeighbour(_ x: Int, _ y: Int, _ z: Int, transparent: [Bool]) -> Bool {
        let around = [(1, 0, 0), (-1, 0, 0), (0, 0, 1), (0, 0, -1), (0, -1, 0)]
        for (dx, dy, dz) in around {
            let nx = x + dx, ny = y + dy, nz = z + dz
            guard inBounds(nx, ny, nz) else { continue }
            let j = index(nx, ny, nz)
            if transparent[Int(blocks[j])] && skyLight[j] < 14 { return true }
        }
        return false
    }

    private static func propagate(_ input: [UInt8], queue initial: [Int32], transparent: [Bool], grid: VoxelGrid) -> [UInt8] {
        var light = input
        var queue = initial
        var head = 0
        let sx = grid.sizeX, sz = grid.sizeZ, sy = grid.sizeY
        let strideY = sx * sz
        let blocks = grid.blocks
        while head < queue.count {
            let i = Int(queue[head])
            head += 1
            let level = light[i]
            if level <= 1 { continue }
            let x = i % sx
            let z = (i / sx) % sz
            let y = i / strideY
            let next = level - 1
            if x > 0 { Self.visit(i - 1, next, &light, &queue, transparent, blocks) }
            if x < sx - 1 { Self.visit(i + 1, next, &light, &queue, transparent, blocks) }
            if z > 0 { Self.visit(i - sx, next, &light, &queue, transparent, blocks) }
            if z < sz - 1 { Self.visit(i + sx, next, &light, &queue, transparent, blocks) }
            if y > 0 { Self.visit(i - strideY, next, &light, &queue, transparent, blocks) }
            if y < sy - 1 { Self.visit(i + strideY, next, &light, &queue, transparent, blocks) }
        }
        return light
    }

    @inline(__always)
    private static func visit(_ j: Int, _ next: UInt8, _ light: inout [UInt8], _ queue: inout [Int32], _ transparent: [Bool], _ blocks: [UInt8]) {
        if light[j] < next && transparent[Int(blocks[j])] {
            light[j] = next
            queue.append(Int32(j))
        }
    }
}

/// A playable map: the voxel grid plus its spawns, named areas and breakable block state.
/// Built on a background thread, then only used on the main thread.
nonisolated final class World: @unchecked Sendable {
    static let chunkSize = VoxelGrid.chunkSize

    private(set) var grid: VoxelGrid
    /// Damage taken so far by breakable blocks.
    private var damage: [Int: Int] = [:]
    /// Chunks whose mesh is out of date.
    var dirtyChunks: Set<BlockPos> = []

    var name = "Map"
    var spawnsT: [SpawnPoint] = []
    var spawnsCT: [SpawnPoint] = []
    var zones: [MapZone] = []
    var sites: [BombSite] = []
    /// Zones held in King of the Hill, in the order they move through. Empty means the bomb sites.
    var hills: [BombSite] = []
    var dummySpots: [DummySpot] = []
    var targetWall: (min: BlockPos, max: BlockPos)?
    var hostageSpots: [Vec3] = []
    var rescueZones: [MapZone] = []
    var grenadeSpots: [GrenadeSpot] = []
    /// Points defenders hold around each site, with the direction they watch.
    var holdSpots: [[(position: Vec3, yaw: Float)]] = []
    var nav: NavGrid?
    var ladderTops: [Vec3] = []
    private var original: [UInt8] = []
    var sky = SkyStyle(zenith: Vec3(0.24, 0.47, 0.82), horizon: Vec3(0.85, 0.82, 0.74),
                       sunColor: Vec3(1, 0.95, 0.85), sunDirection: simd_normalize(Vec3(0.45, 0.8, 0.35)),
                       ambient: 0.42, cloudiness: 0.5)

    var sizeX: Int { grid.sizeX }
    var sizeY: Int { grid.sizeY }
    var sizeZ: Int { grid.sizeZ }
    var chunksX: Int { (sizeX + World.chunkSize - 1) / World.chunkSize }
    var chunksY: Int { (sizeY + World.chunkSize - 1) / World.chunkSize }
    var chunksZ: Int { (sizeZ + World.chunkSize - 1) / World.chunkSize }
    var center: Vec3 { Vec3(Float(sizeX) / 2, Float(sizeY) / 3, Float(sizeZ) / 2) }

    init(sizeX: Int, sizeY: Int, sizeZ: Int) {
        grid = VoxelGrid(sizeX: sizeX, sizeY: sizeY, sizeZ: sizeZ)
    }

    @inline(__always) func inBounds(_ x: Int, _ y: Int, _ z: Int) -> Bool { grid.inBounds(x, y, z) }

    @inline(__always) func block(_ x: Int, _ y: Int, _ z: Int) -> Block {
        Block(rawValue: grid.rawBlock(x, y, z)) ?? .air
    }

    @inline(__always) func block(at p: BlockPos) -> Block { block(p.x, p.y, p.z) }

    @inline(__always) func light(_ x: Int, _ y: Int, _ z: Int) -> (sky: UInt8, lamp: UInt8) { grid.light(x, y, z) }

    /// Light at a point in the world, 0...1, used to shade entities and particles.
    func brightness(at p: Vec3) -> Float {
        let l = light(Int(floor(p.x)), Int(floor(p.y)), Int(floor(p.z)))
        let s = pow(Float(l.sky) / 15, 1.4) * 0.9 + 0.1
        let b = pow(Float(l.lamp) / 15, 1.5) * 1.1
        return max(s, b)
    }

    /// Writes a block while building the map (no light update, no dirty tracking).
    func put(_ x: Int, _ y: Int, _ z: Int, _ block: Block) {
        guard inBounds(x, y, z) else { return }
        grid.blocks[grid.index(x, y, z)] = block.rawValue
    }

    func computeLighting() { grid.computeLighting() }

    /// Builds the bot navigation grid (call once the map is finished).
    func buildNav() {
        nav = NavGrid(grid: grid)
        var tops: [Vec3] = []
        for y in 1..<(sizeY - 1) {
            for z in 0..<sizeZ {
                for x in 0..<sizeX where block(x, y, z) == .ladder && block(x, y + 1, z) != .ladder {
                    tops.append(Vec3(Float(x) + 0.5, Float(y) + 1, Float(z) + 0.5))
                }
            }
        }
        ladderTops = tops
    }

    /// Remembers the blocks as built, so broken glass and crates come back each round.
    func snapshotOriginal() {
        if original.isEmpty { original = grid.blocks }
    }

    func restoreOriginal() {
        guard original.count == grid.blocks.count else { return }
        for i in 0..<original.count where grid.blocks[i] != original[i] {
            let x = i % sizeX
            let z = (i / sizeX) % sizeZ
            let y = i / (sizeX * sizeZ)
            if let block = Block(rawValue: original[i]) { set(x, y, z, block) }
        }
        damage.removeAll()
    }

    /// Changes a block during play and marks the affected chunks for remeshing.
    func set(_ x: Int, _ y: Int, _ z: Int, _ block: Block) {
        guard inBounds(x, y, z) else { return }
        let i = grid.index(x, y, z)
        grid.blocks[i] = block.rawValue
        damage[i] = nil
        let cs = World.chunkSize
        for dx in -1...1 {
            for dy in -1...1 {
                for dz in -1...1 {
                    let bx = x + dx, by = y + dy, bz = z + dz
                    guard bx >= 0, by >= 0, bz >= 0 else { continue }
                    let c = BlockPos(bx / cs, by / cs, bz / cs)
                    if c.x < chunksX, c.y < chunksY, c.z < chunksZ { dirtyChunks.insert(c) }
                }
            }
        }
    }

    /// Applies damage to a breakable block. Returns true when the block breaks.
    func damageBlock(_ x: Int, _ y: Int, _ z: Int, amount: Int) -> Bool {
        let info = block(x, y, z).info
        guard info.hitPoints > 0, inBounds(x, y, z) else { return false }
        let i = grid.index(x, y, z)
        let total = (damage[i] ?? 0) + amount
        if total >= info.hitPoints {
            set(x, y, z, .air)
            return true
        }
        damage[i] = total
        return false
    }

    func isSolid(_ x: Int, _ y: Int, _ z: Int) -> Bool { block(x, y, z).info.solid }

    func zone(at p: Vec3) -> MapZone? { zones.first { $0.contains(p) } }
}
