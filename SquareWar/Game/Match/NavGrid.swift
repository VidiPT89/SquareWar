//
//  NavGrid.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import simd

/// Walkable cells of a map and the links between them, for bot path finding.
/// A cell is a block column position where a soldier can stand: solid floor below, two blocks of room above.
/// Links join neighbours that can be walked, stepped (half block), jumped (one block), dropped (up to three) or climbed (ladders).
nonisolated struct NavGrid: Sendable {
    struct Node: Sendable {
        var x: Int32, y: Int32, z: Int32
        /// Height of the feet, with half blocks counted.
        var floor: Float
        var ladder: Bool
    }

    struct Link: Sendable {
        var target: Int32
        var cost: Float
        /// Moving along this link needs a jump.
        var jump: Bool
    }

    private(set) var nodes: [Node] = []
    private(set) var linkStart: [Int32] = []
    private(set) var links: [Link] = []
    private var lookup: [Int: Int32] = [:]
    private let sizeX: Int, sizeY: Int, sizeZ: Int

    var count: Int { nodes.count }

    init(grid: VoxelGrid) {
        sizeX = grid.sizeX
        sizeY = grid.sizeY
        sizeZ = grid.sizeZ
        let table = Block.allCases.map(\.info)
        func info(_ x: Int, _ y: Int, _ z: Int) -> BlockInfo { table[Int(grid.rawBlock(x, y, z))] }
        func free(_ x: Int, _ y: Int, _ z: Int) -> Bool { !info(x, y, z).solid }

        for y in 1..<(sizeY - 2) {
            for z in 0..<sizeZ {
                for x in 0..<sizeX {
                    let here = info(x, y, z)
                    let below = info(x, y - 1, z)
                    var floorHeight: Float?
                    if here.solid && here.shape == .slab {
                        if free(x, y + 1, z) && free(x, y + 2, z) { floorHeight = Float(y) + 0.5 }
                    } else if !here.solid {
                        let standsOnSolid = below.solid && below.shape == .full
                        let onLadder = here.climbable || (below.climbable && !standsOnSolid)
                        if (standsOnSolid || here.climbable) && free(x, y + 1, z) { floorHeight = Float(y) }
                        else if onLadder && free(x, y + 1, z) { floorHeight = Float(y) }
                    }
                    guard let h = floorHeight else { continue }
                    lookup[key(x, y, z)] = Int32(nodes.count)
                    nodes.append(Node(x: Int32(x), y: Int32(y), z: Int32(z), floor: h, ladder: here.climbable))
                }
            }
        }
        buildLinks(free: free)
    }

    private func key(_ x: Int, _ y: Int, _ z: Int) -> Int { (y * sizeZ + z) * sizeX + x }

    /// The node in a cell; nil outside the map, so neighbours never wrap around an edge.
    private func find(_ x: Int, _ y: Int, _ z: Int) -> Int32? {
        guard x >= 0, y >= 0, z >= 0, x < sizeX, y < sizeY, z < sizeZ else { return nil }
        return lookup[key(x, y, z)]
    }

    func node(at x: Int, _ y: Int, _ z: Int) -> Int? {
        find(x, y, z).map(Int.init)
    }

    private mutating func buildLinks(free: (Int, Int, Int) -> Bool) {
        linkStart = [Int32](repeating: 0, count: nodes.count + 1)
        var all: [Link] = []
        all.reserveCapacity(nodes.count * 6)
        let directions = [(1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (1, -1), (-1, 1), (-1, -1)]
        for (index, n) in nodes.enumerated() {
            linkStart[index] = Int32(all.count)
            let x = Int(n.x), y = Int(n.y), z = Int(n.z)
            for (dx, dz) in directions {
                let diagonal = dx != 0 && dz != 0
                if diagonal {
                    // No cutting corners: both side cells must be open at body height.
                    guard free(x + dx, y, z) && free(x + dx, y + 1, z) && free(x, y, z + dz) && free(x, y + 1, z + dz) else { continue }
                }
                for dy in [0, 1, -1, -2, -3] {
                    guard let t = find(x + dx, y + dy, z + dz) else { continue }
                    let target = nodes[Int(t)]
                    let rise = target.floor - n.floor
                    if rise > 1.01 { continue }
                    if rise > 0.55 {
                        // A jump needs head room above the start.
                        guard free(x, y + 2, z) else { continue }
                    }
                    if rise < -0.55 {
                        // Dropping down: the space over the lower cell must be open at our height.
                        guard free(x + dx, y, z + dz) && free(x + dx, y + 1, z + dz) else { continue }
                    }
                    let flat: Float = diagonal ? 1.414 : 1
                    let cost = flat + max(0, rise) * 1.5 + (rise < -1 ? 0.5 : 0)
                    all.append(Link(target: t, cost: cost, jump: rise > 0.55))
                    break
                }
            }
            if n.ladder || nodeIsAboveLadder(index) {
                for dy in [1, -1] {
                    if let t = find(x, y + dy, z) { all.append(Link(target: t, cost: 1.2, jump: false)) }
                }
            }
        }
        linkStart[nodes.count] = Int32(all.count)
        links = all
    }

    private func nodeIsAboveLadder(_ index: Int) -> Bool {
        let n = nodes[index]
        guard let below = find(Int(n.x), Int(n.y) - 1, Int(n.z)) else { return false }
        return nodes[Int(below)].ladder
    }

    func neighbours(_ index: Int) -> ArraySlice<Link> {
        links[Int(linkStart[index])..<Int(linkStart[index + 1])]
    }

    func position(_ index: Int) -> Vec3 {
        let n = nodes[index]
        return Vec3(Float(n.x) + 0.5, n.floor, Float(n.z) + 0.5)
    }

    /// The walkable cell nearest to a point (searching a few blocks around it).
    func nearest(to p: Vec3) -> Int? {
        let cx = Int(floor(p.x)), cy = Int(floor(p.y + 0.3)), cz = Int(floor(p.z))
        var best: (Int, Float)?
        for r in 0...3 {
            for dy in [0, -1, 1, -2, 2] {
                for dz in -r...r {
                    for dx in -r...r where max(abs(dx), abs(dz)) == r {
                        guard let i = find(cx + dx, cy + dy, cz + dz) else { continue }
                        let d = simd_distance_squared(position(Int(i)), p)
                        if d < (best?.1 ?? .greatestFiniteMagnitude) { best = (Int(i), d) }
                    }
                }
            }
            if best != nil { return best?.0 }
        }
        return nil
    }

    /// A* search between two points. Returns the cells to walk through, start excluded.
    /// Cells in `avoid` are treated as walls (used to look for alternative routes).
    func path(from a: Vec3, to b: Vec3, maxExpanded: Int = 20_000, avoid: Set<Int> = []) -> [Vec3]? {
        guard let start = nearest(to: a), let goal = nearest(to: b) else { return nil }
        if start == goal { return [b] }
        let goalPos = position(goal)
        var gScore = [Float](repeating: .greatestFiniteMagnitude, count: nodes.count)
        var cameFrom = [Int32](repeating: -1, count: nodes.count)
        var closed = [Bool](repeating: false, count: nodes.count)
        var heap = MinHeap()
        gScore[start] = 0
        heap.push(simd_distance(position(start), goalPos), start)
        var expanded = 0
        while let (_, current) = heap.pop() {
            if current == goal { break }
            if closed[current] { continue }
            closed[current] = true
            expanded += 1
            if expanded > maxExpanded { return nil }
            for link in neighbours(current) {
                let t = Int(link.target)
                if closed[t] || avoid.contains(t) { continue }
                let g = gScore[current] + link.cost
                if g < gScore[t] {
                    gScore[t] = g
                    cameFrom[t] = Int32(current)
                    heap.push(g + simd_distance(position(t), goalPos), t)
                }
            }
        }
        guard cameFrom[goal] >= 0 else { return nil }
        var result: [Vec3] = []
        var c = goal
        while c != start {
            result.append(position(c))
            c = Int(cameFrom[c])
        }
        result.reverse()
        return result
    }

    /// True when the link from one cell to the next needs a jump.
    func needsJump(from a: Vec3, to b: Vec3) -> Bool {
        b.y - a.y > 0.55
    }

    /// Simple binary heap keyed by priority.
    private struct MinHeap {
        private var items: [(Float, Int)] = []

        mutating func push(_ priority: Float, _ value: Int) {
            items.append((priority, value))
            var i = items.count - 1
            while i > 0 {
                let parent = (i - 1) / 2
                if items[parent].0 <= items[i].0 { break }
                items.swapAt(parent, i)
                i = parent
            }
        }

        mutating func pop() -> (Float, Int)? {
            guard !items.isEmpty else { return nil }
            let top = items[0]
            let last = items.removeLast()
            if !items.isEmpty {
                items[0] = last
                var i = 0
                while true {
                    let l = i * 2 + 1, r = l + 1
                    var smallest = i
                    if l < items.count && items[l].0 < items[smallest].0 { smallest = l }
                    if r < items.count && items[r].0 < items[smallest].0 { smallest = r }
                    if smallest == i { break }
                    items.swapAt(i, smallest)
                    i = smallest
                }
            }
            return top
        }
    }
}
