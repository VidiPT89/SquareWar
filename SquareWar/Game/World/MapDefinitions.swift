//
//  MapDefinitions.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import simd

nonisolated enum MapID: String, CaseIterable, Identifiable, Sendable {
    case sandstoneCitadel, frostbyteStation, harbor17, blocktownOffice, jungleRuins, pixelArena
    case metroLine, millbrookVillage, reactorPlant, skylineRooftops, aimRange

    var id: String { rawValue }
    var titleKey: String { "map.\(rawValue)" }
    var isPlayable: Bool { true }
}

/// Helpers to write a map out of boxes.
nonisolated struct MapBuilder {
    let world: World

    func fill(_ x0: Int, _ y0: Int, _ z0: Int, _ x1: Int, _ y1: Int, _ z1: Int, _ block: Block) {
        for y in min(y0, y1)...max(y0, y1) {
            for z in min(z0, z1)...max(z0, z1) {
                for x in min(x0, x1)...max(x0, x1) { world.put(x, y, z, block) }
            }
        }
    }

    /// Opens an area from `y0` up to the sky.
    func carve(_ x0: Int, _ z0: Int, _ x1: Int, _ z1: Int, from y0: Int) {
        fill(x0, y0, z0, x1, world.sizeY - 1, z1, .air)
    }

    /// Opens a covered passage `height` blocks tall.
    func tunnel(_ x0: Int, _ z0: Int, _ x1: Int, _ z1: Int, from y0: Int, height: Int) {
        fill(x0, y0, z0, x1, y0 + height - 1, z1, .air)
    }

    func floor(_ x0: Int, _ z0: Int, _ x1: Int, _ z1: Int, y: Int, _ block: Block) {
        fill(x0, y, z0, x1, y, z1, block)
    }

    func crates(_ x: Int, _ y: Int, _ z: Int, width: Int = 2, depth: Int = 2, height: Int = 2) {
        fill(x, y, z, x + width - 1, y + height - 1, z + depth - 1, .crate)
    }

    func palm(_ x: Int, _ y: Int, _ z: Int, height: Int = 6) {
        fill(x, y, z, x, y + height - 1, z, .log)
        let top = y + height
        for dx in -2...2 {
            for dz in -2...2 where abs(dx) + abs(dz) <= 3 {
                world.put(x + dx, top - 1, z + dz, .leaves)
            }
        }
        for dx in -1...1 { for dz in -1...1 { world.put(x + dx, top, z + dz, .leaves) } }
        for (dx, dz) in [(3, 0), (-3, 0), (0, 3), (0, -3)] { world.put(x + dx, top - 2, z + dz, .leaves) }
        world.put(x, top - 1, z, .log)
    }

    /// Writes text in blocks on a wall that faces along Z (letters run along +X).
    func letters(_ text: String, x: Int, top: Int, z: Int, block: Block) {
        let glyphs = VoxelFont.cells(for: text)
        for cell in glyphs.cells { world.put(x + cell.x, top - cell.y, z, block) }
    }

    /// A ring painted on the floor around a bomb site.
    func ring(_ cx: Int, _ cz: Int, radius: Int, y: Int, block: Block) {
        for dx in -radius...radius {
            for dz in -radius...radius where max(abs(dx), abs(dz)) == radius {
                world.put(cx + dx, y, cz + dz, block)
            }
        }
    }

    /// Stairs climbing `rise` blocks in half steps along +X (or -X when `step` is -1).
    func stairsX(fromX: Int, step: Int, y: Int, z0: Int, z1: Int, rise: Int, block: Block, slab: Block) {
        for i in 0..<(rise * 2) {
            let x = fromX + i * step
            let fullHeight = i / 2
            if fullHeight > 0 { fill(x, y, z0, x, y + fullHeight - 1, z1, block) }
            if i % 2 == 0 { fill(x, y + fullHeight, z0, x, y + fullHeight, z1, slab) }
            else { fill(x, y + fullHeight, z0, x, y + fullHeight, z1, block) }
        }
    }

    /// A ladder climbing from `y0` to `y1` in one column.
    func ladder(x: Int, z: Int, from y0: Int, to y1: Int) {
        for y in y0...y1 { world.put(x, y, z, .ladder) }
    }

    /// A hollow building: walls, floor and roof, empty inside.
    func building(_ x0: Int, _ z0: Int, _ x1: Int, _ z1: Int, y: Int, height: Int, wall: Block, floor: Block, roof: Block?) {
        fill(x0, y, z0, x1, y + height - 1, z1, wall)
        fill(x0 + 1, y, z0 + 1, x1 - 1, y + height - 1, z1 - 1, .air)
        fill(x0 + 1, y - 1, z0 + 1, x1 - 1, y - 1, z1 - 1, floor)
        if let roof { fill(x0, y + height, z0, x1, y + height, z1, roof) }
    }

    /// A shipping container, six long and three wide.
    func container(_ x: Int, _ y: Int, _ z: Int, alongX: Bool, block: Block) {
        if alongX { fill(x, y, z, x + 5, y + 2, z + 2, block) } else { fill(x, y, z, x + 2, y + 2, z + 5, block) }
    }

    /// A tree with a round crown.
    func tree(_ x: Int, _ y: Int, _ z: Int, height: Int, leaves: Block) {
        fill(x, y, z, x, y + height - 1, z, .log)
        let top = y + height
        for dy in -2...1 {
            let r = dy == 1 ? 1 : 2
            for dx in -r...r { for dz in -r...r where abs(dx) + abs(dz) <= r + 1 { world.put(x + dx, top + dy, z + dz, leaves) } }
        }
        world.put(x, top - 1, z, .log)
    }

    func lampsAlongCeiling(_ x0: Int, _ z0: Int, _ x1: Int, _ z1: Int, y: Int, spacing: Int) {
        for z in stride(from: min(z0, z1), through: max(z0, z1), by: spacing) {
            for x in stride(from: min(x0, x1), through: max(x0, x1), by: spacing) { world.put(x, y, z, .lamp) }
        }
    }
}

nonisolated enum MapLibrary {
    static func make(_ id: MapID) -> World {
        let world: World
        switch id {
        case .aimRange: world = aimRange()
        case .sandstoneCitadel: world = sandstoneCitadel()
        case .frostbyteStation: world = frostbyteStation()
        case .harbor17: world = harbor17()
        case .blocktownOffice: world = blocktownOffice()
        case .jungleRuins: world = jungleRuins()
        case .pixelArena: world = pixelArena()
        case .metroLine: world = metroLine()
        case .millbrookVillage: world = millbrookVillage()
        case .reactorPlant: world = reactorPlant()
        case .skylineRooftops: world = skylineRooftops()
        }
        world.buildNav()
        return world
    }

    // MARK: - Sandstone Citadel

    /// Desert fortress for Bomb Defusal: long corridor to A, covered tunnels to B, open mid.
    // swiftlint:disable:next function_body_length
    static func sandstoneCitadel() -> World {
        let w = World(sizeX: 112, sizeY: 40, sizeZ: 112)
        w.name = "Sandstone Citadel"
        let b = MapBuilder(world: w)
        let g = 6, top = g + 7

        // Ground and the rock mass the corridors are carved out of.
        b.fill(0, 0, 0, 111, 0, 111, .bedrock)
        b.fill(0, 1, 0, 111, g - 2, 111, .stone)
        b.fill(0, g - 1, 0, 111, g - 1, 111, .sand)
        for z in 0..<112 {
            for x in 0..<112 {
                let region = Hash.unit(x / 9, z / 9, seed: 21)
                for y in g...top {
                    let block: Block
                    if y == g { block = .sandstoneSmooth }
                    else if y == top { block = .sandstoneSmooth }
                    else if y == top - 1 { block = .sandstoneChiseled }
                    else { block = region > 0.62 ? .sandstoneBrick : .sandstone }
                    w.put(x, y, z, block)
                }
            }
        }

        // Spawns
        b.carve(40, 92, 72, 106, from: g)                 // T spawn
        b.carve(44, 6, 68, 18, from: g)                   // CT spawn
        // Mid and CT mid
        b.carve(52, 36, 60, 92, from: g)
        b.carve(52, 18, 60, 36, from: g)
        // A site, Long A and the way out of T spawn
        b.carve(78, 12, 102, 36, from: g)
        b.carve(72, 94, 100, 102, from: g)
        b.carve(92, 36, 100, 102, from: g)
        // Short A catwalk from mid
        b.carve(60, 52, 77, 57, from: g)
        // CT connectors
        b.carve(68, 9, 78, 15, from: g)
        b.carve(34, 9, 44, 15, from: g)
        // B site, entrance and courtyard
        b.carve(10, 12, 34, 36, from: g)
        b.carve(18, 36, 25, 46, from: g)
        b.carve(16, 70, 27, 80, from: g)
        // Covered tunnels (3 blocks tall)
        b.tunnel(18, 94, 39, 101, from: g, height: 3)
        b.tunnel(18, 46, 25, 101, from: g, height: 3)
        b.tunnel(26, 64, 51, 68, from: g, height: 3)
        b.carve(16, 70, 27, 80, from: g)

        // Crenellations on every wall top next to an open area.
        for z in 1..<111 {
            for x in 1..<111 where w.block(x, top, z) != .air && (x + z) % 2 == 0 {
                let open = w.block(x + 1, top, z) == .air || w.block(x - 1, top, z) == .air ||
                    w.block(x, top, z + 1) == .air || w.block(x, top, z - 1) == .air
                if open { w.put(x, top + 1, z, .sandstoneSmooth) }
            }
        }

        // Towers at the corners of the fortress, crowned with lamps.
        for (tx, tz) in [(36, 2), (72, 2), (36, 108), (104, 106), (4, 40), (106, 40)] {
            b.fill(tx - 2, g, tz - 2, tx + 1, top + 7, tz + 1, .sandstoneBrick)
            b.fill(tx - 2, top + 7, tz - 2, tx + 1, top + 7, tz + 1, .sandstoneChiseled)
            for (dx, dz) in [(-2, -2), (1, -2), (-2, 1), (1, 1)] { w.put(tx + dx, top + 8, tz + dz, .sandstoneSmooth) }
            w.put(tx, top + 8, tz, .lamp)
        }

        // Paths and floors
        b.floor(53, 20, 59, 91, y: g - 1, .sandstoneSmooth)
        b.floor(55, 20, 57, 91, y: g - 1, .gravel)
        for z in stride(from: 94, through: 101, by: 1) { b.floor(72, z, 99, z, y: g - 1, z % 4 == 0 ? .sandRipple : .sand) }
        b.floor(18, 46, 25, 101, y: g - 1, .cobble)
        b.floor(18, 94, 39, 101, y: g - 1, .cobble)
        b.floor(26, 64, 51, 68, y: g - 1, .cobble)
        b.floor(45, 7, 67, 17, y: g - 1, .tiles)
        b.floor(16, 70, 27, 80, y: g - 1, .sandRipple)

        // Tunnel lamps
        b.lampsAlongCeiling(21, 50, 22, 98, y: g + 3, spacing: 6)
        b.lampsAlongCeiling(22, 97, 38, 98, y: g + 3, spacing: 6)
        b.lampsAlongCeiling(28, 66, 50, 66, y: g + 3, spacing: 6)

        // Mid doors: a wall with a double door left ajar.
        b.fill(52, g, 48, 60, top, 49, .sandstoneBrick)
        b.fill(54, g, 48, 58, g + 3, 49, .air)
        b.fill(54, g + 4, 48, 58, g + 4, 49, .sandstoneChiseled)
        b.fill(54, g, 47, 54, g + 2, 47, .planks)
        b.fill(58, g, 50, 58, g + 2, 50, .planks)
        b.crates(53, g, 60)
        b.crates(58, g, 74, width: 2, depth: 1, height: 1)
        b.crates(53, g, 84, width: 1, depth: 2, height: 2)

        // Long doors
        b.fill(92, g, 76, 100, top, 77, .sandstoneBrick)
        b.fill(95, g, 76, 98, g + 3, 77, .air)
        b.fill(95, g + 4, 76, 98, g + 4, 77, .sandstoneChiseled)
        b.fill(94, g, 75, 94, g + 2, 75, .planks)
        b.crates(97, g, 56)
        b.crates(92, g, 44, width: 2, depth: 2, height: 1)
        b.fill(99, g, 66, 100, g, 67, .barrel)

        // Short A catwalk climbing out of mid
        b.fill(66, g, 52, 77, g + 2, 57, .sandstoneSmooth)
        b.stairsX(fromX: 60, step: 1, y: g, z0: 52, z1: 57, rise: 3, block: .sandstoneSmooth, slab: .slabSandstone)
        b.fill(66, g + 3, 52, 71, g + 3, 52, .sandstoneBrick)
        // Short A: the catwalk carries on north, raised, onto the A platform.
        b.carve(72, 36, 77, 51, from: g)
        b.fill(72, g, 36, 77, g + 2, 51, .sandstoneSmooth)
        w.put(74, g + 7, 44, .lamp)

        // A site: raised platform on the west side, stairs down to the plaza.
        b.fill(78, g, 12, 84, g + 2, 36, .sandstoneSmooth)
        b.fill(84, g + 3, 12, 84, g + 3, 21, .sandstoneBrick)
        b.fill(84, g + 3, 28, 84, g + 3, 36, .sandstoneBrick)
        b.fill(85, g, 22, 85, g + 1, 27, .sandstoneSmooth)
        b.fill(85, g + 2, 22, 85, g + 2, 27, .slabSandstone)
        b.fill(86, g, 22, 86, g + 1, 27, .sandstoneSmooth)
        b.fill(87, g, 22, 87, g, 27, .sandstoneSmooth)
        b.fill(87, g + 1, 22, 87, g + 1, 27, .slabSandstone)
        b.fill(88, g, 22, 88, g, 27, .sandstoneSmooth)
        b.fill(89, g, 22, 89, g, 27, .slabSandstone)
        b.ring(93, 24, radius: 4, y: g - 1, block: .paintRed)
        b.crates(91, g, 21, width: 2, depth: 2, height: 2)
        b.crates(95, g, 26, width: 2, depth: 1, height: 1)
        b.crates(99, g, 14, width: 2, depth: 2, height: 3)
        b.fill(100, g, 33, 101, g + 1, 34, .hay)
        b.letters("A", x: 91, top: g + 7, z: 11, block: .paintRed)
        b.palm(98, g, 30, height: 7)
        // Small bunker with windows on the A site.
        b.fill(86, g, 13, 92, g + 4, 17, .clayWhite)
        b.fill(87, g, 14, 91, g + 3, 16, .air)
        b.fill(86, g + 4, 13, 92, g + 4, 17, .planks)
        b.fill(88, g + 1, 17, 90, g + 2, 17, .glass)
        b.fill(92, g + 1, 14, 92, g + 2, 16, .glass)
        b.fill(86, g, 15, 86, g + 2, 15, .air)

        // B site: covered porch, crates, painted ring and letter.
        b.ring(20, 24, radius: 4, y: g - 1, block: .paintBlue)
        b.letters("B", x: 18, top: g + 7, z: 11, block: .paintBlue)
        for (px, pz) in [(26, 14), (33, 14), (26, 22), (33, 22)] { b.fill(px, g, pz, px, g + 3, pz, .log) }
        b.fill(26, g + 4, 14, 33, g + 4, 22, .planks)
        b.fill(26, g + 5, 14, 33, g + 5, 22, .awningCream)
        b.fill(27, g + 5, 15, 32, g + 5, 21, .air)
        b.crates(18, g, 21, width: 3, depth: 2, height: 2)
        b.crates(12, g, 30, width: 2, depth: 2, height: 1)
        b.crates(28, g, 30, width: 2, depth: 2, height: 3)
        b.fill(13, g, 14, 13, g, 15, .barrel)
        b.palm(14, g, 18, height: 6)

        // B courtyard: daylight between the tunnels.
        b.palm(21, g, 75, height: 6)
        b.fill(17, g, 71, 18, g, 72, .hay)
        b.crates(25, g, 77, width: 2, depth: 2, height: 1)

        // T spawn market: stalls with awnings, a house with glass windows.
        b.palm(42, g, 94, height: 7)
        b.palm(70, g, 104, height: 6)
        for sx in [60, 66] {
            b.fill(sx, g, 97, sx, g + 2, 97, .log)
            b.fill(sx + 3, g, 97, sx + 3, g + 2, 97, .log)
            b.fill(sx, g + 3, 96, sx + 3, g + 3, 98, .awningRed)
            b.fill(sx, g, 98, sx + 3, g, 98, .crate)
        }
        b.fill(44, g, 98, 51, g + 4, 104, .brick)
        b.fill(45, g, 99, 50, g + 3, 103, .air)
        b.fill(44, g + 4, 98, 51, g + 4, 104, .planks)
        b.fill(47, g, 98, 48, g + 2, 98, .air)
        b.fill(45, g + 1, 104, 50, g + 2, 104, .glass)
        b.fill(51, g + 1, 100, 51, g + 2, 102, .glass)
        b.fill(44, g + 1, 100, 44, g + 2, 102, .glass)
        w.put(47, g + 3, 101, .lamp)
        b.fill(64, g, 103, 65, g, 104, .barrel)
        b.fill(56, g, 104, 58, g + 1, 105, .hay)

        // CT spawn: palms, crates, a fountain-like planter.
        b.palm(47, g, 9, height: 6)
        b.palm(65, g, 9, height: 7)
        b.fill(54, g, 10, 58, g, 14, .sandstoneChiseled)
        b.fill(55, g, 11, 57, g, 13, .grass)
        w.put(56, g + 1, 12, .leaves)
        b.crates(62, g, 11, width: 2, depth: 2, height: 1)

        // Light for the open areas at night-ish corners.
        for (lx, lz) in [(52, 92), (60, 92), (92, 102), (100, 94), (18, 46), (25, 46), (52, 36), (60, 36)] {
            w.put(lx, g + 4, lz, .lamp)
        }

        w.spawnsT = (0..<5).map { i in SpawnPoint(position: Vec3(Float(52 + i * 2) + 0.5, Float(g), 100.5), yaw: 0) }
        w.spawnsCT = (0..<5).map { i in SpawnPoint(position: Vec3(Float(50 + i * 3) + 0.5, Float(g), 16.5), yaw: .pi) }
        w.sites = [BombSite(label: "A", center: Vec3(93.5, Float(g), 24.5), radius: 5),
                   BombSite(label: "B", center: Vec3(20.5, Float(g), 24.5), radius: 5)]
        w.zones = [
            MapZone(key: "zone.siteA", minX: 78, minZ: 12, maxX: 102, maxZ: 36),
            MapZone(key: "zone.siteB", minX: 10, minZ: 12, maxX: 34, maxZ: 36),
            MapZone(key: "zone.tSpawn", minX: 40, minZ: 92, maxX: 72, maxZ: 106),
            MapZone(key: "zone.ctSpawn", minX: 44, minZ: 6, maxX: 68, maxZ: 18),
            MapZone(key: "zone.midDoors", minX: 52, minZ: 44, maxX: 60, maxZ: 52),
            MapZone(key: "zone.ctMid", minX: 52, minZ: 18, maxX: 60, maxZ: 43),
            MapZone(key: "zone.mid", minX: 52, minZ: 53, maxX: 60, maxZ: 92),
            MapZone(key: "zone.shortA", minX: 61, minZ: 52, maxX: 77, maxZ: 57),
            MapZone(key: "zone.longDoors", minX: 92, minZ: 72, maxX: 100, maxZ: 80),
            MapZone(key: "zone.longA", minX: 92, minZ: 37, maxX: 100, maxZ: 93),
            MapZone(key: "zone.outsideLong", minX: 72, minZ: 94, maxX: 100, maxZ: 102),
            MapZone(key: "zone.lowerTunnels", minX: 26, minZ: 64, maxX: 51, maxZ: 68),
            MapZone(key: "zone.bCourtyard", minX: 16, minZ: 70, maxX: 27, maxZ: 80),
            MapZone(key: "zone.upperTunnels", minX: 18, minZ: 46, maxX: 39, maxZ: 101),
            MapZone(key: "zone.bEntrance", minX: 18, minZ: 36, maxX: 25, maxZ: 45),
            MapZone(key: "zone.ctToA", minX: 68, minZ: 9, maxX: 78, maxZ: 15),
            MapZone(key: "zone.ctToB", minX: 34, minZ: 9, maxX: 44, maxZ: 15)
        ]
        let fy = Float(g)
        w.dummySpots = [
            DummySpot(position: Vec3(56.5, fy, 70.5), yaw: 0, motion: .still, armored: false),
            DummySpot(position: Vec3(56.5, fy, 40.5), yaw: 0, motion: .strafe(3), armored: true),
            DummySpot(position: Vec3(56.5, fy, 26.5), yaw: 0, motion: .crouch, armored: true),
            DummySpot(position: Vec3(96.5, fy, 64.5), yaw: 0, motion: .strafe(2.5), armored: false),
            DummySpot(position: Vec3(96.5, fy, 40.5), yaw: 0, motion: .still, armored: true),
            DummySpot(position: Vec3(93.5, fy, 30.5), yaw: 0, motion: .strafe(3.5), armored: true),
            DummySpot(position: Vec3(81.5, Float(g + 3), 18.5), yaw: 0, motion: .still, armored: true),
            DummySpot(position: Vec3(89.5, fy, 15.5), yaw: 0, motion: .crouch, armored: false),
            DummySpot(position: Vec3(21.5, fy, 30.5), yaw: 0, motion: .strafe(3), armored: true),
            DummySpot(position: Vec3(15.5, fy, 22.5), yaw: 0, motion: .still, armored: false),
            DummySpot(position: Vec3(30.5, fy, 18.5), yaw: 0, motion: .crouch, armored: true),
            DummySpot(position: Vec3(21.5, fy, 58.5), yaw: 0, motion: .still, armored: false),
            DummySpot(position: Vec3(70.5, Float(g + 3), 54.5), yaw: 0, motion: .strafe(1.5), armored: false)
        ]
        // A ladder up the side of the A platform.
        b.ladder(x: 85, z: 33, from: g, to: g + 2)
        w.put(84, g + 3, 33, .air)
        w.holdSpots = [
            [(Vec3(81.5, Float(g + 3), 30.5), Float.pi), (Vec3(96.5, fy, 20.5), Float.pi), (Vec3(88.5, fy, 33.5), Float.pi - 0.3)],
            [(Vec3(14.5, fy, 20.5), Float.pi - 0.4), (Vec3(29.5, fy, 26.5), Float.pi + 0.4), (Vec3(22.5, fy, 16.5), Float.pi)]
        ]
        w.grenadeSpots = [
            GrenadeSpot(team: .terrorist, from: Vec3(96.5, fy, 86.5), radius: 4, target: Vec3(96.5, fy, 70.5), kind: .smokeGrenade),
            GrenadeSpot(team: .terrorist, from: Vec3(21.5, fy, 54.5), radius: 4, target: Vec3(21.5, fy, 38.5), kind: .smokeGrenade),
            GrenadeSpot(team: .terrorist, from: Vec3(56.5, fy, 62.5), radius: 4, target: Vec3(56.5, fy, 44.5), kind: .smokeGrenade)
        ]
        w.computeLighting()
        return w
    }

    // MARK: - Aim Range

    /// Open-air hall for aim training: a firing line and a wall where targets appear.
    static func aimRange() -> World {
        let w = World(sizeX: 48, sizeY: 28, sizeZ: 64)
        w.name = "Aim Range"
        let b = MapBuilder(world: w)
        let g = 4
        b.fill(0, 0, 0, 47, g - 1, 63, .concreteDark)
        b.fill(0, g, 0, 47, 20, 63, .concrete)
        b.fill(2, g, 2, 45, 27, 61, .air)
        b.fill(0, 20, 0, 47, 20, 63, .concreteDark)
        b.fill(2, 20, 2, 45, 20, 61, .air)
        for z in stride(from: 4, through: 60, by: 7) {
            w.put(1, 12, z, .lamp)
            w.put(46, 12, z, .lamp)
        }
        b.floor(2, 2, 45, 61, y: g - 1, .concreteDark)
        for z in stride(from: 2, through: 61, by: 2) { b.floor(23, z, 24, z, y: g - 1, .concrete) }
        b.fill(2, g, 2, 45, 19, 3, .concreteDark)
        b.fill(6, g + 1, 3, 41, g + 14, 3, .clayWhite)
        b.fill(2, g, 50, 45, g, 50, .metal)
        b.fill(2, g, 51, 45, g, 61, .tiles)
        b.letters("AIM", x: 15, top: g + 13, z: 3, block: .paintRed)
        w.targetWall = (BlockPos(8, g + 1, 10), BlockPos(39, g + 12, 30))
        w.spawnsT = [SpawnPoint(position: Vec3(24, Float(g + 1), 56), yaw: 0)]
        w.spawnsCT = w.spawnsT
        w.zones = [MapZone(key: "zone.firingLine", minX: 0, minZ: 0, maxX: 47, maxZ: 63)]
        w.sky = SkyStyle(zenith: Vec3(0.16, 0.22, 0.45), horizon: Vec3(0.95, 0.62, 0.4), sunColor: Vec3(1, 0.85, 0.7),
                         sunDirection: simd_normalize(Vec3(-0.5, 0.55, -0.4)), ambient: 0.5, cloudiness: 0.35)
        w.computeLighting()
        return w
    }
}
