//
//  NewMaps.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import simd

nonisolated extension MapBuilder {
    /// A round wall or column: every cell whose centre lies between `inner` and `outer` from the middle.
    func cylinder(cx: Int, cz: Int, inner: Float, outer: Float, y0: Int, y1: Int, _ block: Block) {
        let r = Int(outer.rounded(.up))
        for dz in -r...r {
            for dx in -r...r {
                let d = (Float(dx * dx + dz * dz)).squareRoot()
                guard d >= inner && d <= outer else { continue }
                fill(cx + dx, y0, cz + dz, cx + dx, y1, cz + dz, block)
            }
        }
    }

    /// Lamps set into the ceiling of covered areas, on a grid, wherever there is a roof within `reach`.
    func ceilingLamps(_ x0: Int, _ z0: Int, _ x1: Int, _ z1: Int, floor y0: Int, reach: Int, spacing: Int) {
        for z in stride(from: z0, through: z1, by: spacing) {
            for x in stride(from: x0, through: x1, by: spacing) {
                guard !world.isSolid(x, y0, z) else { continue }
                for y in (y0 + 2)...(y0 + reach) where world.isSolid(x, y, z) {
                    world.put(x, y, z, .lamp)
                    break
                }
            }
        }
    }

    /// Stairs climbing `rise` blocks in half steps along +Z (or -Z when `step` is -1).
    func stairsZ(fromZ: Int, step: Int, y: Int, x0: Int, x1: Int, rise: Int, block: Block, slab: Block) {
        for i in 0..<(rise * 2) {
            let z = fromZ + i * step
            let fullHeight = i / 2
            if fullHeight > 0 { fill(x0, y, z, x1, y + fullHeight - 1, z, block) }
            fill(x0, y + fullHeight, z, x1, y + fullHeight, z, i % 2 == 0 ? slab : block)
        }
    }

    /// A small house with a pitched-looking roof, doors two blocks tall and glass windows.
    func house(_ x0: Int, _ z0: Int, _ x1: Int, _ z1: Int, y: Int, wall: Block, roof: Block, doors: [(Int, Int)]) {
        building(x0, z0, x1, z1, y: y, height: 4, wall: wall, floor: .planks, roof: roof)
        fill(x0 + 1, y + 5, z0 + 1, x1 - 1, y + 5, z1 - 1, roof)
        for (x, z) in doors { fill(x, y, z, x, y + 1, z, .air) }
        for x in stride(from: x0 + 2, to: x1 - 1, by: 3) {
            world.put(x, y + 2, z0, .glass)
            world.put(x, y + 2, z1, .glass)
        }
        for z in stride(from: z0 + 2, to: z1 - 1, by: 3) {
            world.put(x0, y + 2, z, .glass)
            world.put(x1, y + 2, z, .glass)
        }
    }
}

// swiftlint:disable function_body_length
nonisolated extension MapLibrary {
    // MARK: - Metro Line

    /// An underground station for bomb defusal: a platform hall in the middle with a parked train,
    /// a ticket hall at B and a maintenance depot at A, joined by service tunnels.
    static func metroLine() -> World {
        let w = World(sizeX: 96, sizeY: 24, sizeZ: 96)
        w.name = "Metro Line"
        let b = MapBuilder(world: w)
        let g = 4
        b.fill(0, 0, 0, 95, 0, 95, .bedrock)
        b.fill(0, 1, 0, 95, g - 2, 95, .stone)
        b.fill(0, g - 1, 0, 95, g - 1, 95, .tiles)
        b.fill(0, g, 0, 95, g + 9, 95, .concrete)

        b.tunnel(36, 82, 60, 93, from: g, height: 5)     // T entrance
        b.tunnel(36, 2, 60, 12, from: g, height: 5)      // CT entrance
        b.tunnel(18, 38, 78, 58, from: g, height: 7)     // platform hall
        b.tunnel(64, 14, 90, 34, from: g, height: 6)     // A depot
        b.tunnel(6, 14, 32, 34, from: g, height: 6)      // B ticket hall
        b.tunnel(44, 58, 52, 82, from: g, height: 5)     // T to the platforms
        b.tunnel(44, 12, 52, 38, from: g, height: 5)     // CT to the platforms
        b.tunnel(60, 84, 86, 90, from: g, height: 4)     // T east service tunnel
        b.tunnel(80, 34, 86, 90, from: g, height: 4)
        b.tunnel(10, 84, 36, 90, from: g, height: 4)     // T west service tunnel
        b.tunnel(10, 34, 16, 90, from: g, height: 4)
        b.tunnel(66, 33, 72, 39, from: g, height: 5)     // platforms to A
        b.tunnel(24, 33, 30, 39, from: g, height: 5)     // platforms to B
        b.tunnel(60, 6, 70, 16, from: g, height: 5)      // CT to A
        b.tunnel(26, 6, 36, 16, from: g, height: 5)      // CT to B

        // Floors: tracks along the hall, a yellow edge on each platform.
        b.floor(18, 44, 78, 46, y: g - 1, .gravel)
        b.floor(18, 50, 78, 52, y: g - 1, .gravel)
        for z in [44, 46, 50, 52] { b.floor(18, z, 78, z, y: g - 1, .steelBeam) }
        b.floor(18, 43, 78, 43, y: g - 1, .hazard)
        b.floor(18, 53, 78, 53, y: g - 1, .hazard)
        b.floor(10, 34, 16, 90, y: g - 1, .concreteDark)
        b.floor(80, 34, 86, 90, y: g - 1, .concreteDark)
        b.floor(64, 14, 90, 34, y: g - 1, .concreteDark)

        // A parked train on the north track: cover with windows, doors open in the middle.
        b.fill(26, g, 50, 52, g + 3, 52, .containerBlue)
        b.fill(26, g + 2, 50, 52, g + 2, 52, .glass)
        b.fill(38, g, 50, 40, g + 1, 52, .air)
        b.fill(26, g + 3, 50, 52, g + 3, 52, .metal)
        // Pillars along the platforms.
        for x in stride(from: 22, through: 74, by: 8) {
            b.fill(x, g, 40, x, g + 6, 40, .concreteDark)
            b.fill(x, g, 56, x, g + 6, 56, .concreteDark)
        }
        b.fill(58, g, 47, 62, g + 1, 48, .crate)
        b.crates(66, g, 55, width: 2, depth: 2, height: 2)
        b.crates(28, g, 41, width: 2, depth: 1, height: 1)

        // A: depot with a maintenance car, shelves and crates.
        b.fill(70, g, 18, 82, g + 2, 20, .containerYellow)
        b.fill(74, g, 18, 76, g + 1, 20, .air)
        b.crates(84, g, 26, width: 2, depth: 2, height: 2)
        b.crates(66, g, 28, width: 2, depth: 2, height: 1)
        b.fill(86, g, 15, 89, g + 3, 15, .metalGrate)
        b.fill(76, g, 30, 78, g + 1, 31, .barrel)
        b.ring(77, 25, radius: 4, y: g - 1, block: .paintRed)
        b.letters("A", x: 74, top: g + 5, z: 13, block: .paintRed)

        // B: ticket hall with gates, kiosks and benches.
        for x in stride(from: 9, through: 29, by: 4) { b.fill(x, g, 30, x, g, 30, .metal) }
        b.fill(10, g, 18, 14, g + 2, 20, .officeWall)
        b.fill(24, g, 18, 28, g + 2, 20, .officeWall)
        b.fill(17, g, 24, 21, g, 25, .darkPlanks)
        b.crates(8, g, 26, width: 2, depth: 2, height: 1)
        b.ring(19, 24, radius: 4, y: g - 1, block: .paintBlue)
        b.letters("B", x: 17, top: g + 5, z: 13, block: .paintBlue)

        // Spawn cover and lights.
        b.crates(40, g, 86, width: 2, depth: 2, height: 1)
        b.crates(54, g, 86, width: 2, depth: 2, height: 1)
        b.crates(40, g, 7, width: 2, depth: 2, height: 1)
        b.crates(54, g, 7, width: 2, depth: 2, height: 1)
        b.ceilingLamps(4, 2, 92, 93, floor: g, reach: 8, spacing: 6)

        let fy = Float(g)
        w.spawnsT = (0..<5).map { SpawnPoint(position: Vec3(Float(39 + $0 * 4) + 0.5, fy, 90.5), yaw: 0) }
        w.spawnsCT = (0..<5).map { SpawnPoint(position: Vec3(Float(39 + $0 * 4) + 0.5, fy, 4.5), yaw: .pi) }
        w.sites = [BombSite(label: "A", center: Vec3(77.5, fy, 25.5), radius: 5),
                   BombSite(label: "B", center: Vec3(19.5, fy, 24.5), radius: 5)]
        w.hills = [BombSite(label: "A", center: Vec3(48.5, fy, 48.5), radius: 5)] + w.sites.map { BombSite(label: $0.label == "A" ? "B" : "C", center: $0.center, radius: 5) }
        w.zones = [
            MapZone(key: "zone.depot", minX: 64, minZ: 14, maxX: 90, maxZ: 34),
            MapZone(key: "zone.ticketHall", minX: 6, minZ: 14, maxX: 32, maxZ: 34),
            MapZone(key: "zone.platforms", minX: 18, minZ: 35, maxX: 78, maxZ: 58),
            MapZone(key: "zone.eastTunnel", minX: 79, minZ: 35, maxX: 86, maxZ: 90),
            MapZone(key: "zone.westTunnel", minX: 10, minZ: 35, maxX: 17, maxZ: 90),
            MapZone(key: "zone.tSpawn", minX: 36, minZ: 59, maxX: 60, maxZ: 93),
            MapZone(key: "zone.ctSpawn", minX: 26, minZ: 2, maxX: 70, maxZ: 13)
        ]
        w.holdSpots = [
            [(Vec3(84.5, fy, 22.5), Float.pi - 0.4), (Vec3(68.5, fy, 22.5), Float.pi + 0.4), (Vec3(77.5, fy, 16.5), Float.pi)],
            [(Vec3(8.5, fy, 20.5), Float.pi - 0.3), (Vec3(29.5, fy, 24.5), Float.pi + 0.3), (Vec3(19.5, fy, 16.5), Float.pi)]
        ]
        w.grenadeSpots = [
            GrenadeSpot(team: .terrorist, from: Vec3(83.5, fy, 46.5), radius: 4, target: Vec3(83.5, fy, 33.5), kind: .smokeGrenade),
            GrenadeSpot(team: .terrorist, from: Vec3(13.5, fy, 46.5), radius: 4, target: Vec3(13.5, fy, 33.5), kind: .smokeGrenade),
            GrenadeSpot(team: .counterTerrorist, from: Vec3(48.5, fy, 30.5), radius: 4, target: Vec3(48.5, fy, 54.5), kind: .flashbang)
        ]
        w.dummySpots = [
            DummySpot(position: Vec3(77.5, fy, 25.5), yaw: 0, motion: .still, armored: true),
            DummySpot(position: Vec3(19.5, fy, 24.5), yaw: 0, motion: .strafe(3), armored: false),
            DummySpot(position: Vec3(48.5, fy, 47.5), yaw: 0, motion: .strafe(3), armored: true),
            DummySpot(position: Vec3(83.5, fy, 60.5), yaw: 0, motion: .crouch, armored: false),
            DummySpot(position: Vec3(13.5, fy, 60.5), yaw: 0, motion: .still, armored: false)
        ]
        w.sky = SkyStyle(zenith: Vec3(0.2, 0.24, 0.3), horizon: Vec3(0.5, 0.52, 0.55), sunColor: Vec3(1, 0.9, 0.8),
                         sunDirection: simd_normalize(Vec3(0.3, 0.8, 0.4)), ambient: 0.3, cloudiness: 0.6)
        w.computeLighting()
        return w
    }

    // MARK: - Millbrook Village

    /// A farming village for bomb defusal: a barn at A, the market square at B,
    /// houses and hay along the lanes between them.
    static func millbrookVillage() -> World {
        let w = World(sizeX: 96, sizeY: 30, sizeZ: 96)
        w.name = "Millbrook Village"
        let b = MapBuilder(world: w)
        let g = 4
        b.fill(0, 0, 0, 95, 0, 95, .bedrock)
        b.fill(0, 1, 0, 95, g - 2, 95, .dirt)
        b.fill(0, g - 1, 0, 95, g - 1, 95, .grass)
        // Stone wall around the village.
        b.fill(0, g, 0, 95, g + 4, 0, .cobble)
        b.fill(0, g, 95, 95, g + 4, 95, .cobble)
        b.fill(0, g, 0, 0, g + 4, 95, .cobble)
        b.fill(95, g, 0, 95, g + 4, 95, .cobble)

        // Lanes.
        b.floor(45, 2, 50, 93, y: g - 1, .gravel)
        b.floor(4, 46, 91, 49, y: g - 1, .gravel)
        b.floor(18, 34, 21, 46, y: g - 1, .gravel)
        b.floor(74, 32, 77, 46, y: g - 1, .gravel)
        // Fields of dirt rows.
        for z in stride(from: 62, through: 76, by: 2) { b.floor(62, z, 88, z, y: g - 1, .dirt) }
        for z in stride(from: 62, through: 76, by: 2) { b.floor(6, z, 32, z, y: g - 1, .dirt) }

        // A: the barn, wide doors on three sides, hay inside.
        b.building(66, 14, 86, 32, y: g, height: 6, wall: .darkPlanks, floor: .planks, roof: .planks)
        b.fill(67, g + 6, 15, 85, g + 6, 31, .awningRed)
        b.fill(73, g, 32, 78, g + 2, 32, .air)
        b.fill(66, g, 21, 66, g + 2, 25, .air)
        b.fill(77, g, 14, 79, g + 2, 14, .air)
        b.fill(68, g, 16, 70, g + 1, 18, .hay)
        b.fill(82, g, 27, 84, g + 1, 30, .hay)
        b.fill(82, g, 16, 84, g, 18, .hay)
        b.fill(70, g, 27, 71, g, 28, .barrel)
        b.crates(79, g, 22, width: 2, depth: 2, height: 1)
        b.ring(76, 23, radius: 4, y: g - 1, block: .paintRed)

        // B: the market square with a well and stalls.
        b.floor(8, 14, 32, 34, y: g - 1, .cobble)
        b.cylinder(cx: 20, cz: 24, inner: 1.2, outer: 2.2, y0: g, y1: g, .cobble)
        b.fill(19, g - 1, 23, 21, g - 1, 25, .water)
        for (x, z) in [(10, 16), (26, 16), (10, 30)] {
            for (dx, dz) in [(0, 0), (3, 0), (0, 3), (3, 3)] { b.fill(x + dx, g, z + dz, x + dx, g + 2, z + dz, .log) }
            b.fill(x, g + 3, z, x + 3, g + 3, z + 3, (x + z) % 2 == 0 ? .awningCream : .awningRed)
            b.fill(x + 1, g, z + 1, x + 2, g, z + 2, .crate)
        }
        b.ring(20, 24, radius: 5, y: g - 1, block: .paintBlue)
        b.house(6, 4, 16, 12, y: g, wall: .clayWhite, roof: .clayRed, doors: [(11, 12)])

        // Houses along the lanes, each with a door to walk through.
        b.house(54, 18, 62, 28, y: g, wall: .clayWhite, roof: .clayRed, doors: [(54, 23), (62, 23)])
        b.house(34, 24, 42, 34, y: g, wall: .brick, roof: .concreteDark, doors: [(38, 34), (38, 24)])
        b.house(56, 58, 66, 70, y: g, wall: .clayWhite, roof: .clayBlue, doors: [(56, 64), (61, 58)])
        b.house(30, 58, 40, 70, y: g, wall: .brick, roof: .clayRed, doors: [(40, 64), (35, 58)])
        b.house(78, 52, 88, 58, y: g, wall: .clayWhite, roof: .clayRed, doors: [(83, 52)])
        b.house(8, 52, 18, 58, y: g, wall: .clayWhite, roof: .clayBlue, doors: [(13, 52)])

        // Hay bales, carts and trees for cover.
        for (x, z) in [(52, 40), (40, 42), (58, 52), (24, 40), (70, 40), (64, 78), (30, 80)] { b.fill(x, g, z, x + 1, g + 1, z + 1, .hay) }
        for (x, z) in [(48, 30), (47, 66)] { b.fill(x, g, z, x, g, z + 2, .planks); b.fill(x - 1, g, z, x - 1, g, z, .log) }
        for (x, z) in [(6, 40), (90, 40), (36, 88), (60, 88), (36, 8), (60, 8), (26, 84), (70, 84), (90, 10), (88, 88), (6, 88)] {
            b.tree(x, g, z, height: 5 + (x + z) % 2, leaves: .leaves)
        }
        for (x, z) in [(46, 46), (49, 49), (20, 47), (75, 48)] { w.put(x, g + 3, z, .lamp); w.put(x, g + 2, z, .log); w.put(x, g + 1, z, .log); w.put(x, g, z, .log) }

        let fy = Float(g)
        w.spawnsT = (0..<5).map { SpawnPoint(position: Vec3(Float(39 + $0 * 4) + 0.5, fy, 90.5), yaw: 0) }
        w.spawnsCT = (0..<5).map { SpawnPoint(position: Vec3(Float(39 + $0 * 4) + 0.5, fy, 4.5), yaw: .pi) }
        w.sites = [BombSite(label: "A", center: Vec3(76.5, fy, 23.5), radius: 5),
                   BombSite(label: "B", center: Vec3(20.5, fy, 24.5), radius: 5.5)]
        w.hills = [BombSite(label: "A", center: Vec3(47.5, fy, 47.5), radius: 5)] + w.sites.map { BombSite(label: $0.label == "A" ? "B" : "C", center: $0.center, radius: 5) }
        w.zones = [
            MapZone(key: "zone.barn", minX: 66, minZ: 14, maxX: 86, maxZ: 32),
            MapZone(key: "zone.market", minX: 4, minZ: 13, maxX: 33, maxZ: 35),
            MapZone(key: "zone.mid", minX: 34, minZ: 36, maxX: 62, maxZ: 57),
            MapZone(key: "zone.eastFields", minX: 63, minZ: 36, maxX: 94, maxZ: 80),
            MapZone(key: "zone.westFields", minX: 1, minZ: 36, maxX: 33, maxZ: 80),
            MapZone(key: "zone.tSpawn", minX: 30, minZ: 81, maxX: 66, maxZ: 94),
            MapZone(key: "zone.ctSpawn", minX: 30, minZ: 1, maxX: 66, maxZ: 13)
        ]
        w.holdSpots = [
            [(Vec3(84.5, fy, 22.5), Float.pi - 0.5), (Vec3(68.5, fy, 29.5), Float.pi + 0.3), (Vec3(76.5, fy, 10.5), Float.pi)],
            [(Vec3(9.5, fy, 22.5), Float.pi - 0.3), (Vec3(31.5, fy, 27.5), Float.pi + 0.3), (Vec3(20.5, fy, 12.5), Float.pi)]
        ]
        w.grenadeSpots = [
            GrenadeSpot(team: .terrorist, from: Vec3(75.5, fy, 50.5), radius: 4, target: Vec3(75.5, fy, 34.5), kind: .smokeGrenade),
            GrenadeSpot(team: .terrorist, from: Vec3(19.5, fy, 50.5), radius: 4, target: Vec3(19.5, fy, 36.5), kind: .smokeGrenade)
        ]
        w.dummySpots = [
            DummySpot(position: Vec3(76.5, fy, 23.5), yaw: 0, motion: .still, armored: true),
            DummySpot(position: Vec3(20.5, fy, 28.5), yaw: 0, motion: .strafe(3), armored: false),
            DummySpot(position: Vec3(47.5, fy, 40.5), yaw: 0, motion: .strafe(3), armored: true),
            DummySpot(position: Vec3(75.5, fy, 60.5), yaw: 0, motion: .crouch, armored: false),
            DummySpot(position: Vec3(20.5, fy, 60.5), yaw: 0, motion: .still, armored: false)
        ]
        w.sky = SkyStyle(zenith: Vec3(0.32, 0.55, 0.85), horizon: Vec3(0.95, 0.8, 0.6), sunColor: Vec3(1, 0.85, 0.6),
                         sunDirection: simd_normalize(Vec3(-0.5, 0.55, 0.4)), ambient: 0.45, cloudiness: 0.35)
        w.computeLighting()
        return w
    }

    // MARK: - Reactor Plant

    /// A power plant for bomb defusal: the reactor hall at B, a cooling tower at A,
    /// and a yard of pipes, tanks and containers between them.
    static func reactorPlant() -> World {
        let w = World(sizeX: 96, sizeY: 32, sizeZ: 96)
        w.name = "Reactor Plant"
        let b = MapBuilder(world: w)
        let g = 4
        b.fill(0, 0, 0, 95, 0, 95, .bedrock)
        b.fill(0, 1, 0, 95, g - 2, 95, .stone)
        b.fill(0, g - 1, 0, 95, g - 1, 95, .concrete)
        b.fill(0, g, 0, 95, g + 5, 0, .concreteDark)
        b.fill(0, g, 95, 95, g + 5, 95, .concreteDark)
        b.fill(0, g, 0, 0, g + 5, 95, .concreteDark)
        b.fill(95, g, 0, 95, g + 5, 95, .concreteDark)
        for x in stride(from: 4, through: 92, by: 8) { b.floor(x, 46, x + 3, 49, y: g - 1, .hazard) }

        // B: the reactor hall, a core in the middle behind a glass ring.
        b.building(6, 12, 40, 44, y: g, height: 9, wall: .concrete, floor: .concreteDark, roof: .concreteDark)
        b.cylinder(cx: 23, cz: 28, inner: 0, outer: 3.2, y0: g, y1: g + 7, .metal)
        b.cylinder(cx: 23, cz: 28, inner: 0, outer: 1.5, y0: g + 8, y1: g + 8, .lamp)
        b.cylinder(cx: 23, cz: 28, inner: 5.6, outer: 6.4, y0: g, y1: g, .glass)
        for (x0, z0, x1, z1) in [(21, 44, 25, 44), (40, 26, 40, 30), (13, 12, 16, 12), (6, 34, 6, 37)] {
            b.fill(x0, g, z0, x1, g + 2, z1, .air)
        }
        b.fill(8, g, 14, 11, g + 1, 16, .metalGrate)
        b.fill(34, g, 38, 38, g + 1, 42, .crate)
        b.fill(8, g, 40, 10, g + 2, 42, .barrel)
        b.fill(34, g, 14, 37, g + 3, 15, .steelBeam)
        b.ceilingLamps(8, 14, 38, 42, floor: g, reach: 10, spacing: 6)
        b.ring(23, 28, radius: 8, y: g - 1, block: .paintBlue)
        b.letters("B", x: 21, top: g + 7, z: 12, block: .paintBlue)

        // A: inside the cooling tower, entered from three sides.
        b.cylinder(cx: 72, cz: 26, inner: 10, outer: 11.2, y0: g, y1: g + 9, .concrete)
        b.cylinder(cx: 72, cz: 26, inner: 10, outer: 11.2, y0: g + 10, y1: g + 10, .hazard)
        b.fill(70, g, 34, 74, g + 2, 38, .air)
        b.fill(59, g, 24, 63, g + 2, 28, .air)
        b.fill(70, g, 13, 74, g + 2, 17, .air)
        b.fill(66, g, 22, 68, g + 1, 23, .crate)
        b.fill(76, g, 29, 78, g + 1, 31, .crate)
        b.fill(77, g, 19, 78, g + 2, 20, .steelBeam)
        b.ring(72, 26, radius: 4, y: g - 1, block: .paintRed)

        // The yard: tanks, pipes and containers.
        b.cylinder(cx: 54, cz: 54, inner: 0, outer: 3.2, y0: g, y1: g + 9, .metal)
        b.cylinder(cx: 54, cz: 54, inner: 0, outer: 3.2, y0: g + 10, y1: g + 10, .hazard)
        b.cylinder(cx: 30, cz: 64, inner: 0, outer: 2.6, y0: g, y1: g + 6, .metal)
        b.fill(60, g + 4, 40, 90, g + 4, 41, .steelBeam)
        for x in stride(from: 60, through: 90, by: 10) { b.fill(x, g, 40, x, g + 3, 40, .steelBeam) }
        b.container(40, g, 66, alongX: true, block: .containerGreen)
        b.container(62, g, 66, alongX: true, block: .containerRed)
        b.container(76, g, 54, alongX: false, block: .containerBlue)
        b.container(14, g, 52, alongX: false, block: .containerYellow)
        b.fill(44, g, 30, 50, g + 1, 31, .concreteDark)
        b.crates(84, g, 70, width: 2, depth: 2, height: 2)
        b.crates(8, g, 74, width: 2, depth: 2, height: 2)
        b.crates(42, g, 42, width: 2, depth: 2, height: 1)
        // A raised walkway in mid with stairs.
        b.fill(56, g, 62, 62, g + 2, 64, .concreteDark)
        b.stairsX(fromX: 55, step: -1, y: g, z0: 62, z1: 64, rise: 3, block: .concreteDark, slab: .slabStone)
        for (x, z) in [(20, 80), (76, 80), (48, 20), (88, 48), (8, 48)] { b.fill(x, g, z, x, g + 3, z, .steelBeam); w.put(x, g + 4, z, .lamp) }

        let fy = Float(g)
        w.spawnsT = (0..<5).map { SpawnPoint(position: Vec3(Float(39 + $0 * 4) + 0.5, fy, 90.5), yaw: 0) }
        w.spawnsCT = (0..<5).map { SpawnPoint(position: Vec3(Float(39 + $0 * 4) + 0.5, fy, 4.5), yaw: .pi) }
        w.sites = [BombSite(label: "A", center: Vec3(72.5, fy, 26.5), radius: 5),
                   BombSite(label: "B", center: Vec3(23.5, fy, 37.5), radius: 5)]
        w.hills = [BombSite(label: "A", center: Vec3(48.5, fy, 50.5), radius: 5),
                   BombSite(label: "B", center: Vec3(72.5, fy, 26.5), radius: 5),
                   BombSite(label: "C", center: Vec3(23.5, fy, 37.5), radius: 5)]
        w.zones = [
            MapZone(key: "zone.coolingTower", minX: 60, minZ: 14, maxX: 84, maxZ: 38),
            MapZone(key: "zone.reactorHall", minX: 6, minZ: 12, maxX: 40, maxZ: 44),
            MapZone(key: "zone.yard", minX: 41, minZ: 39, maxX: 94, maxZ: 80),
            MapZone(key: "zone.westYard", minX: 1, minZ: 45, maxX: 40, maxZ: 80),
            MapZone(key: "zone.tSpawn", minX: 30, minZ: 81, maxX: 66, maxZ: 94),
            MapZone(key: "zone.ctSpawn", minX: 30, minZ: 1, maxX: 66, maxZ: 11)
        ]
        w.holdSpots = [
            [(Vec3(79.5, fy, 22.5), Float.pi - 0.5), (Vec3(65.5, fy, 30.5), Float.pi + 0.4), (Vec3(72.5, fy, 18.5), Float.pi)],
            [(Vec3(10.5, fy, 30.5), Float.pi - 0.3), (Vec3(36.5, fy, 28.5), Float.pi + 0.3), (Vec3(23.5, fy, 18.5), Float.pi)]
        ]
        w.grenadeSpots = [
            GrenadeSpot(team: .terrorist, from: Vec3(72.5, fy, 50.5), radius: 4, target: Vec3(72.5, fy, 37.5), kind: .smokeGrenade),
            GrenadeSpot(team: .terrorist, from: Vec3(23.5, fy, 54.5), radius: 4, target: Vec3(23.5, fy, 44.5), kind: .smokeGrenade)
        ]
        w.dummySpots = [
            DummySpot(position: Vec3(72.5, fy, 26.5), yaw: 0, motion: .still, armored: true),
            DummySpot(position: Vec3(23.5, fy, 37.5), yaw: 0, motion: .strafe(3), armored: false),
            DummySpot(position: Vec3(48.5, fy, 47.5), yaw: 0, motion: .strafe(3), armored: true),
            DummySpot(position: Vec3(72.5, fy, 60.5), yaw: 0, motion: .crouch, armored: false),
            DummySpot(position: Vec3(23.5, fy, 60.5), yaw: 0, motion: .still, armored: false)
        ]
        w.sky = SkyStyle(zenith: Vec3(0.36, 0.42, 0.5), horizon: Vec3(0.78, 0.74, 0.66), sunColor: Vec3(1, 0.88, 0.7),
                         sunDirection: simd_normalize(Vec3(0.5, 0.6, -0.3)), ambient: 0.42, cloudiness: 0.7)
        w.computeLighting()
        return w
    }

    // MARK: - Skyline Rooftops

    /// City rooftops high above the street, joined by railed bridges: a helipad at A
    /// and a billboard roof at B. Parapets and railed bridges keep everyone on the roofs.
    static func skylineRooftops() -> World {
        let w = World(sizeX: 96, sizeY: 44, sizeZ: 96)
        w.name = "Skyline Rooftops"
        let b = MapBuilder(world: w)
        let r = 22
        b.fill(0, 0, 0, 95, 0, 95, .bedrock)
        b.fill(0, 1, 0, 95, 1, 95, .concreteDark)
        for x in stride(from: 2, through: 92, by: 6) { b.floor(x, 46, x + 2, 49, y: 1, .clayWhite) }

        struct Roof { var x0, z0, x1, z1: Int; var wall: Block }
        let roofs = [
            Roof(x0: 26, z0: 78, x1: 70, z1: 94, wall: .brick),          // T spawn
            Roof(x0: 28, z0: 1, x1: 68, z1: 18, wall: .concrete),        // CT spawn
            Roof(x0: 62, z0: 22, x1: 93, z1: 50, wall: .concrete),       // A
            Roof(x0: 3, z0: 22, x1: 34, z1: 50, wall: .clayWhite),       // B
            Roof(x0: 40, z0: 34, x1: 56, z1: 62, wall: .brick),          // mid tower
            Roof(x0: 64, z0: 56, x1: 92, z1: 74, wall: .clayWhite),      // south-east
            Roof(x0: 4, z0: 56, x1: 30, z1: 74, wall: .concrete)         // south-west
        ]
        for roof in roofs {
            b.fill(roof.x0, 2, roof.z0, roof.x1, r - 2, roof.z1, roof.wall)
            b.floor(roof.x0, roof.z0, roof.x1, roof.z1, y: r - 1, .concreteDark)
            // Rows of windows down the walls.
            for y in stride(from: 3, through: r - 4, by: 3) {
                for x in stride(from: roof.x0 + 1, to: roof.x1, by: 2) {
                    w.put(x, y, roof.z0, .glass); w.put(x, y, roof.z1, .glass)
                }
                for z in stride(from: roof.z0 + 1, to: roof.z1, by: 2) {
                    w.put(roof.x0, y, z, .glass); w.put(roof.x1, y, z, .glass)
                }
            }
            // A parapet two blocks tall around the edge, solid with a window every few blocks,
            // so the roofs do not all see each other across the gaps.
            for x in roof.x0...roof.x1 {
                let block: Block = x % 5 == 0 ? .glass : .concreteDark
                b.fill(x, r, roof.z0, x, r + 1, roof.z0, block)
                b.fill(x, r, roof.z1, x, r + 1, roof.z1, block)
            }
            for z in roof.z0...roof.z1 {
                let block: Block = z % 5 == 0 ? .glass : .concreteDark
                b.fill(roof.x0, r, z, roof.x0, r + 1, z, block)
                b.fill(roof.x1, r, z, roof.x1, r + 1, z, block)
            }
        }

        /// A walkway between two roofs, three wide, with a railing each side and the ends opened.
        func bridge(_ x0: Int, _ z0: Int, _ x1: Int, _ z1: Int, alongX: Bool) {
            b.fill(x0, r - 1, z0, x1, r - 1, z1, .metalGrate)
            b.fill(x0, r - 2, z0, x1, r - 2, z1, .steelBeam)
            b.fill(x0, r, z0, x1, r + 1, z1, .air)
            if alongX {
                b.fill(x0, r, z0 - 1, x1, r, z0 - 1, .steelBeam)
                b.fill(x0, r, z1 + 1, x1, r, z1 + 1, .steelBeam)
                b.fill(x0, r + 1, z0 - 1, x1, r + 1, z0 - 1, .glass)
                b.fill(x0, r + 1, z1 + 1, x1, r + 1, z1 + 1, .glass)
                b.fill(x0 - 1, r, z0, x0 - 1, r + 1, z1, .air)
                b.fill(x1 + 1, r, z0, x1 + 1, r + 1, z1, .air)
            } else {
                b.fill(x0 - 1, r, z0, x0 - 1, r, z1, .steelBeam)
                b.fill(x1 + 1, r, z0, x1 + 1, r, z1, .steelBeam)
                b.fill(x0 - 1, r + 1, z0, x0 - 1, r + 1, z1, .glass)
                b.fill(x1 + 1, r + 1, z0, x1 + 1, r + 1, z1, .glass)
                b.fill(x0, r, z0 - 1, x1, r + 1, z0 - 1, .air)
                b.fill(x0, r, z1 + 1, x1, r + 1, z1 + 1, .air)
            }
        }
        bridge(47, 63, 49, 77, alongX: false)   // mid to T
        bridge(47, 19, 49, 33, alongX: false)   // mid to CT
        bridge(57, 40, 61, 42, alongX: true)    // mid to A
        bridge(35, 46, 39, 48, alongX: true)    // mid to B
        bridge(67, 75, 69, 77, alongX: false)   // T to south-east
        bridge(27, 75, 29, 77, alongX: false)   // T to south-west
        bridge(80, 51, 82, 55, alongX: false)   // south-east to A
        bridge(14, 51, 16, 55, alongX: false)   // south-west to B
        bridge(64, 19, 66, 21, alongX: false)   // CT to A
        bridge(30, 19, 32, 21, alongX: false)   // CT to B

        // A: a helipad with an H, air units and a stair hut.
        b.floor(72, 31, 82, 41, y: r - 1, .concrete)
        b.ring(77, 36, radius: 5, y: r - 1, block: .paintRed)
        b.floor(74, 33, 74, 39, y: r - 1, .paintRed)
        b.floor(80, 33, 80, 39, y: r - 1, .paintRed)
        b.floor(75, 36, 79, 36, y: r - 1, .paintRed)
        b.fill(65, r, 24, 67, r + 1, 26, .metal)
        b.fill(88, r, 44, 90, r + 1, 47, .metal)
        b.fill(86, r, 24, 90, r + 2, 27, .concrete)
        b.fill(87, r, 27, 88, r + 1, 27, .darkPlanks)
        b.fill(64, r, 46, 66, r + 1, 47, .crate)
        for (x, z) in [(70, 30), (84, 30), (70, 42), (84, 42)] { w.put(x, r, z, .lamp) }

        // B: under a billboard, with water tanks and air units.
        b.fill(6, r, 24, 6, r + 6, 24, .steelBeam)
        b.fill(6, r, 34, 6, r + 6, 34, .steelBeam)
        b.fill(5, r + 3, 24, 5, r + 7, 34, .arenaOrange)
        b.fill(5, r + 7, 24, 5, r + 7, 34, .lamp)
        b.cylinder(cx: 26, cz: 28, inner: 0, outer: 2.2, y0: r + 2, y1: r + 4, .darkPlanks)
        for (dx, dz) in [(-1, -1), (1, -1), (-1, 1), (1, 1)] { b.fill(26 + dx, r, 28 + dz, 26 + dx, r + 1, 28 + dz, .steelBeam) }
        b.fill(12, r, 42, 14, r + 1, 44, .metal)
        b.fill(28, r, 42, 30, r, 46, .crate)
        b.fill(10, r, 26, 12, r + 2, 28, .concrete)
        b.ring(19, 36, radius: 5, y: r - 1, block: .paintBlue)

        // Mid tower: a water tank and an antenna; cover on the spawn roofs.
        b.cylinder(cx: 48, cz: 48, inner: 0, outer: 2.6, y0: r, y1: r + 3, .metal)
        b.fill(48, r + 4, 48, 48, r + 10, 48, .steelBeam)
        w.put(48, r + 11, 48, .lamp)
        b.fill(42, r, 37, 44, r + 1, 38, .metal)
        b.fill(52, r, 58, 54, r + 1, 59, .metal)
        for (x, z) in [(36, 84), (58, 84), (40, 8), (56, 8)] { b.crates(x, r, z, width: 2, depth: 2, height: 1) }
        b.fill(74, r, 62, 78, r + 2, 66, .concrete)
        b.fill(16, r, 62, 20, r + 2, 66, .concrete)
        b.fill(84, r, 68, 85, r + 1, 70, .crate)
        b.fill(8, r, 68, 9, r + 1, 70, .crate)

        // Taller towers around the edge make the skyline.
        for (x0, z0, x1, z1, h) in [(0, 0, 10, 12, 38), (85, 0, 95, 10, 34), (0, 84, 8, 95, 32), (88, 84, 95, 95, 40), (0, 52, 2, 54, 28)] {
            b.fill(x0, 2, z0, x1, h, z1, .concrete)
            for y in stride(from: 4, through: h - 2, by: 3) { b.fill(x0, y, z0, x1, y, z1, .glass); b.fill(x0 + 1, y, z0 + 1, x1 - 1, y, z1 - 1, .concrete) }
            w.put((x0 + x1) / 2, h + 1, (z0 + z1) / 2, .lamp)
        }

        let fy = Float(r)
        w.spawnsT = (0..<5).map { SpawnPoint(position: Vec3(Float(39 + $0 * 4) + 0.5, fy, 89.5), yaw: 0) }
        w.spawnsCT = (0..<5).map { SpawnPoint(position: Vec3(Float(39 + $0 * 4) + 0.5, fy, 5.5), yaw: .pi) }
        w.sites = [BombSite(label: "A", center: Vec3(77.5, fy, 36.5), radius: 5),
                   BombSite(label: "B", center: Vec3(19.5, fy, 36.5), radius: 5)]
        w.hills = [BombSite(label: "A", center: Vec3(48.5, fy, 54.5), radius: 4.5),
                   BombSite(label: "B", center: Vec3(78.5, fy, 68.5), radius: 4.5),
                   BombSite(label: "C", center: Vec3(17.5, fy, 68.5), radius: 4.5)]
        w.zones = [
            MapZone(key: "zone.helipad", minX: 62, minZ: 22, maxX: 93, maxZ: 50),
            MapZone(key: "zone.billboard", minX: 3, minZ: 22, maxX: 34, maxZ: 50),
            MapZone(key: "zone.tower", minX: 35, minZ: 19, maxX: 61, maxZ: 77),
            MapZone(key: "zone.eastRoofs", minX: 62, minZ: 51, maxX: 93, maxZ: 77),
            MapZone(key: "zone.westRoofs", minX: 3, minZ: 51, maxX: 34, maxZ: 77),
            MapZone(key: "zone.tSpawn", minX: 26, minZ: 78, maxX: 70, maxZ: 94),
            MapZone(key: "zone.ctSpawn", minX: 28, minZ: 1, maxX: 68, maxZ: 18)
        ]
        w.holdSpots = [
            [(Vec3(88.5, fy, 36.5), Float.pi - 0.6), (Vec3(68.5, fy, 30.5), Float.pi + 0.4), (Vec3(77.5, fy, 25.5), Float.pi)],
            [(Vec3(8.5, fy, 40.5), Float.pi - 0.4), (Vec3(30.5, fy, 34.5), Float.pi + 0.4), (Vec3(19.5, fy, 25.5), Float.pi)]
        ]
        w.grenadeSpots = [
            GrenadeSpot(team: .terrorist, from: Vec3(81.5, fy, 62.5), radius: 4, target: Vec3(81.5, fy, 48.5), kind: .smokeGrenade),
            GrenadeSpot(team: .terrorist, from: Vec3(15.5, fy, 62.5), radius: 4, target: Vec3(15.5, fy, 48.5), kind: .smokeGrenade)
        ]
        w.dummySpots = [
            DummySpot(position: Vec3(77.5, fy, 36.5), yaw: 0, motion: .still, armored: true),
            DummySpot(position: Vec3(19.5, fy, 36.5), yaw: 0, motion: .strafe(3), armored: false),
            DummySpot(position: Vec3(48.5, fy, 42.5), yaw: 0, motion: .strafe(3), armored: true),
            DummySpot(position: Vec3(78.5, fy, 60.5), yaw: 0, motion: .crouch, armored: false),
            DummySpot(position: Vec3(17.5, fy, 60.5), yaw: 0, motion: .still, armored: false)
        ]
        w.sky = SkyStyle(zenith: Vec3(0.16, 0.22, 0.48), horizon: Vec3(0.98, 0.58, 0.4), sunColor: Vec3(1, 0.7, 0.45),
                         sunDirection: simd_normalize(Vec3(-0.6, 0.35, 0.5)), ambient: 0.5, cloudiness: 0.3)
        w.computeLighting()
        return w
    }
}
// swiftlint:enable function_body_length
