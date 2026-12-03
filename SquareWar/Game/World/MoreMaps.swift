//
//  MoreMaps.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import simd

// swiftlint:disable function_body_length
nonisolated extension MapLibrary {
    // MARK: - Frostbyte Station

    /// Arctic research base for Bomb Defusal: a hangar on A, a lab on B, a frozen lake in mid.
    static func frostbyteStation() -> World {
        let w = World(sizeX: 96, sizeY: 30, sizeZ: 96)
        w.name = "Frostbyte Station"
        let b = MapBuilder(world: w)
        let g = 4
        b.fill(0, 0, 0, 95, 0, 95, .bedrock)
        b.fill(0, 1, 0, 95, g - 2, 95, .stone)
        b.fill(0, g - 1, 0, 95, g - 1, 95, .snow)
        // Perimeter fence of concrete with steel posts.
        for i in 0...95 {
            for (x, z) in [(i, 0), (i, 95), (0, i), (95, i)] {
                b.fill(x, g, z, x, g + 7, z, i % 8 == 0 ? .steelBeam : .concrete)
            }
        }
        // Frozen lake in mid and icy patches on the roads.
        b.floor(38, 40, 58, 58, y: g - 1, .ice)
        b.floor(76, 34, 86, 80, y: g - 1, .concrete)
        b.floor(10, 34, 18, 80, y: g - 1, .concrete)
        for (x, z) in [(80, 50), (12, 64), (46, 70), (60, 22)] { b.floor(x - 2, z - 2, x + 2, z + 2, y: g - 1, .ice) }

        // Walls that split the base into three lanes.
        for x in 1...94 where !(8...18).contains(x) && !(40...56).contains(x) && !(76...88).contains(x) {
            b.fill(x, g, 60, x, g + 4, 61, .metal)
            if x % 6 == 0 { w.put(x, g + 5, 60, .lamp) }
        }
        for x in 1...94 where !(8...18).contains(x) && !(44...52).contains(x) && !(76...88).contains(x) && !(30...36).contains(x) && !(60...66).contains(x) {
            b.fill(x, g, 32, x, g + 4, 33, .concrete)
        }

        // A site: hangar with a catwalk and a ladder.
        b.building(64, 10, 90, 28, y: g, height: 7, wall: .steelBeam, floor: .concrete, roof: .metal)
        b.fill(65, g, 11, 89, g + 5, 27, .air)
        b.fill(64, g + 1, 10, 90, g + 5, 10, .metal)
        b.fill(76, g, 28, 81, g + 3, 28, .air)            // south door
        b.fill(64, g, 17, 64, g + 3, 22, .air)            // west door
        b.fill(84, g, 10, 87, g + 3, 10, .air)            // north door
        b.fill(66, g + 1, 28, 72, g + 2, 28, .glass)
        b.floor(65, 12, 89, 13, y: g + 2, .metalGrate)
        b.ladder(x: 67, z: 14, from: g, to: g + 2)
        b.ring(78, 20, radius: 4, y: g - 1, block: .hazard)
        b.container(68, g, 22, alongX: true, block: .containerBlue)
        b.crates(84, g, 16, width: 2, depth: 2, height: 2)
        b.crates(73, g, 15, width: 2, depth: 1, height: 1)
        b.fill(86, g, 23, 87, g + 1, 24, .barrel)
        b.letters("A", x: 75, top: g + 6, z: 29, block: .paintRed)
        b.lampsAlongCeiling(68, 16, 88, 24, y: g + 6, spacing: 6)

        // B site: laboratory with glass walls.
        b.building(6, 10, 30, 28, y: g, height: 6, wall: .concrete, floor: .tiles, roof: .metal)
        for z in stride(from: 12, through: 26, by: 4) { b.fill(30, g + 1, z, 30, g + 3, z + 1, .glass) }
        for x in stride(from: 8, through: 28, by: 4) { b.fill(x, g + 1, 10, x + 1, g + 3, 10, .glass) }
        b.fill(10, g, 28, 15, g + 3, 28, .air)            // south door
        b.fill(30, g, 18, 30, g + 3, 21, .air)            // east door
        b.fill(18, g, 13, 19, g + 2, 16, .metal)           // server racks
        b.fill(22, g, 13, 23, g + 2, 16, .metal)
        b.fill(8, g, 23, 12, g, 26, .ice)
        b.crates(25, g, 23, width: 2, depth: 2, height: 2)
        b.ring(18, 21, radius: 4, y: g - 1, block: .paintBlue)
        b.letters("B", x: 16, top: g + 5, z: 29, block: .paintBlue)
        b.lampsAlongCeiling(10, 14, 26, 24, y: g + 5, spacing: 5)

        // West lane huts, east lane fuel tanks, mid radar dish.
        b.building(4, 40, 12, 48, y: g, height: 4, wall: .darkPlanks, floor: .planks, roof: .snow)
        b.fill(8, g, 48, 9, g + 2, 48, .air)
        b.fill(12, g, 43, 12, g + 2, 44, .air)
        b.building(14, 66, 21, 74, y: g, height: 4, wall: .darkPlanks, floor: .planks, roof: .snow)
        b.fill(17, g, 66, 18, g + 2, 66, .air)
        b.fill(17, g, 74, 18, g + 2, 74, .air)
        for (x, z) in [(88, 42), (88, 52), (72, 70)] {
            b.fill(x, g, z, x + 3, g + 3, z + 3, .metal)
            b.fill(x, g + 4, z, x + 3, g + 4, z + 3, .steelBeam)
        }
        b.fill(47, g, 48, 49, g + 3, 50, .steelBeam)
        b.fill(45, g + 4, 46, 51, g + 4, 52, .metalGrate)
        w.put(48, g + 5, 49, .lamp)
        b.crates(40, g, 64, width: 2, depth: 2, height: 1)
        b.crates(54, g, 66, width: 2, depth: 2, height: 2)
        b.crates(44, g, 36, width: 2, depth: 1, height: 2)

        // T spawn: supply drop with containers. CT spawn: snowcat garage.
        b.container(32, g, 80, alongX: true, block: .containerRed)
        b.container(58, g, 82, alongX: true, block: .containerGreen)
        b.container(46, g, 76, alongX: false, block: .containerYellow)
        b.building(38, 2, 58, 9, y: g, height: 5, wall: .concrete, floor: .concrete, roof: .metal)
        b.fill(42, g, 9, 54, g + 3, 9, .air)
        b.fill(39, g, 3, 57, g + 4, 8, .air)
        for (x, z) in [(26, 88), (70, 88), (30, 52), (66, 46), (5, 34), (92, 34)] {
            b.fill(x, g, z, x + 1, g, z + 1, .snow)
            w.put(x, g + 1, z, .snow)
        }
        for (x, z) in [(20, 36), (76, 36), (36, 62), (60, 62), (48, 30)] { w.put(x, g + 5, z, .lamp) }

        w.spawnsT = (0..<5).map { SpawnPoint(position: Vec3(Float(40 + $0 * 4) + 0.5, Float(g), 90.5), yaw: 0) }
        w.spawnsCT = (0..<5).map { SpawnPoint(position: Vec3(Float(41 + $0 * 3) + 0.5, Float(g), 5.5), yaw: .pi) }
        w.sites = [BombSite(label: "A", center: Vec3(78.5, Float(g), 20.5), radius: 5),
                   BombSite(label: "B", center: Vec3(18.5, Float(g), 21.5), radius: 5)]
        w.zones = [
            MapZone(key: "zone.hangar", minX: 64, minZ: 10, maxX: 90, maxZ: 28),
            MapZone(key: "zone.lab", minX: 6, minZ: 10, maxX: 30, maxZ: 28),
            MapZone(key: "zone.frozenLake", minX: 36, minZ: 34, maxX: 60, maxZ: 59),
            MapZone(key: "zone.eastRoad", minX: 70, minZ: 33, maxX: 94, maxZ: 59),
            MapZone(key: "zone.westRoad", minX: 1, minZ: 33, maxX: 26, maxZ: 59),
            MapZone(key: "zone.tSpawn", minX: 24, minZ: 62, maxX: 72, maxZ: 94),
            MapZone(key: "zone.ctSpawn", minX: 36, minZ: 1, maxX: 60, maxZ: 12),
            MapZone(key: "zone.ctYard", minX: 31, minZ: 12, maxX: 63, maxZ: 31)
        ]
        let fy = Float(g)
        w.holdSpots = [
            [(Vec3(70.5, fy + 3, 12.5), Float.pi), (Vec3(86.5, fy, 13.5), Float.pi + 0.3), (Vec3(66.5, fy, 25.5), Float.pi - 0.5)],
            [(Vec3(9.5, fy, 13.5), Float.pi - 0.4), (Vec3(27.5, fy, 13.5), Float.pi + 0.5), (Vec3(20.5, fy, 25.5), Float.pi)]
        ]
        w.grenadeSpots = [
            GrenadeSpot(team: .terrorist, from: Vec3(82.5, fy, 50.5), radius: 4, target: Vec3(79.5, fy, 31.5), kind: .smokeGrenade),
            GrenadeSpot(team: .terrorist, from: Vec3(13.5, fy, 50.5), radius: 4, target: Vec3(12.5, fy, 30.5), kind: .smokeGrenade)
        ]
        w.dummySpots = [
            DummySpot(position: Vec3(78.5, fy, 20.5), yaw: 0, motion: .strafe(3), armored: true),
            DummySpot(position: Vec3(70.5, fy + 3, 12.5), yaw: 0, motion: .still, armored: true),
            DummySpot(position: Vec3(18.5, fy, 21.5), yaw: 0, motion: .crouch, armored: false),
            DummySpot(position: Vec3(48.5, fy, 44.5), yaw: 0, motion: .strafe(4), armored: false),
            DummySpot(position: Vec3(82.5, fy, 46.5), yaw: 0, motion: .still, armored: false),
            DummySpot(position: Vec3(14.5, fy, 54.5), yaw: 0, motion: .strafe(2), armored: true)
        ]
        w.sky = SkyStyle(zenith: Vec3(0.45, 0.58, 0.75), horizon: Vec3(0.88, 0.92, 0.96), sunColor: Vec3(0.95, 0.97, 1),
                         sunDirection: simd_normalize(Vec3(-0.3, 0.55, 0.4)), ambient: 0.55, cloudiness: 0.85)
        w.computeLighting()
        return w
    }

    // MARK: - Harbor 17

    /// Container port for Bomb Defusal: stacked containers, a warehouse on B and a canal across the middle.
    static func harbor17() -> World {
        let w = World(sizeX: 104, sizeY: 28, sizeZ: 96)
        w.name = "Harbor 17"
        let b = MapBuilder(world: w)
        let g = 4
        b.fill(0, 0, 0, 103, 0, 95, .bedrock)
        b.fill(0, 1, 0, 103, g - 2, 95, .stone)
        b.fill(0, g - 1, 0, 103, g - 1, 95, .concrete)
        for i in 0...103 { b.fill(i, g, 0, i, g + 6, 0, .brick); b.fill(i, g, 95, i, g + 6, 95, .brick) }
        for i in 0...95 { b.fill(0, g, i, 0, g + 6, i, .brick); b.fill(103, g, i, 103, g + 6, i, .brick) }
        // Canal: one block of water below the quay, crossed by two bridges and a shallow ford.
        b.fill(1, g - 1, 44, 102, g - 1, 50, .water)
        b.fill(1, g - 2, 44, 102, g - 2, 50, .mud)
        for x in 1...102 { w.put(x, g - 1, 43, .hazard); w.put(x, g - 1, 51, .hazard) }
        b.floor(20, 44, 26, 50, y: g - 1, .darkPlanks)
        b.floor(78, 44, 84, 50, y: g - 1, .darkPlanks)
        for x in [20, 26, 78, 84] { for z in [44, 50] { w.put(x, g, z, .steelBeam) } }

        // A site: open quay with a crane.
        b.ring(80, 20, radius: 4, y: g - 1, block: .paintRed)
        b.fill(70, g, 12, 71, g + 12, 13, .steelBeam)
        b.fill(90, g, 12, 91, g + 12, 13, .steelBeam)
        b.fill(70, g + 12, 12, 91, g + 13, 13, .hazard)
        b.fill(79, g + 6, 12, 81, g + 8, 13, .containerYellow)
        b.container(66, g, 22, alongX: true, block: .containerRed)
        b.container(66, g + 3, 22, alongX: true, block: .containerBlue)
        b.container(86, g, 25, alongX: false, block: .containerGreen)
        b.crates(76, g, 16, width: 2, depth: 2, height: 2)
        b.crates(83, g, 22, width: 1, depth: 2, height: 1)
        b.letters("A", x: 78, top: g + 6, z: 1, block: .paintRed)

        // B site: warehouse with a catwalk, ladder and windows.
        b.building(6, 8, 38, 32, y: g, height: 8, wall: .brick, floor: .concrete, roof: .metal)
        b.fill(16, g, 32, 22, g + 4, 32, .air)            // roller door
        b.fill(38, g, 18, 38, g + 3, 21, .air)            // side door
        b.fill(6, g, 24, 6, g + 3, 26, .air)              // back door to the wall path
        for x in stride(from: 9, through: 35, by: 5) { b.fill(x, g + 5, 32, x + 2, g + 6, 32, .glass) }
        b.floor(7, 9, 37, 11, y: g + 3, .metalGrate)
        b.ladder(x: 8, z: 12, from: g, to: g + 3)
        b.ladder(x: 36, z: 12, from: g, to: g + 3)
        b.ring(22, 20, radius: 4, y: g - 1, block: .paintBlue)
        b.container(10, g, 15, alongX: false, block: .containerRed)
        b.crates(28, g, 24, width: 2, depth: 2, height: 3)
        b.crates(25, g, 14, width: 2, depth: 2, height: 1)
        b.fill(32, g, 27, 33, g + 1, 28, .barrel)
        b.letters("B", x: 20, top: g + 7, z: 33, block: .paintBlue)
        b.lampsAlongCeiling(10, 16, 34, 28, y: g + 7, spacing: 6)

        // Container yard south of the canal: lanes between stacks.
        let colors: [Block] = [.containerRed, .containerBlue, .containerGreen, .containerYellow]
        var k = 0
        for z in stride(from: 56, through: 74, by: 9) {
            for x in stride(from: 8, through: 92, by: 14) where !(44...56).contains(x) {
                b.container(x, g, z, alongX: true, block: colors[k % 4])
                if (x + z) % 3 == 0 { b.container(x, g + 3, z, alongX: true, block: colors[(k + 1) % 4]) }
                k += 1
            }
        }
        // North yard between the sites.
        for (x, z, along) in [(44, 22, false), (56, 30, true), (48, 36, true)] {
            b.container(x, g, z, alongX: along, block: colors[k % 4]); k += 1
        }
        b.crates(60, g, 16, width: 2, depth: 2, height: 2)
        // T spawn on the south docks, CT spawn by the harbour office.
        b.building(46, 2, 60, 10, y: g, height: 5, wall: .clayWhite, floor: .tiles, roof: .planks)
        b.fill(50, g, 10, 56, g + 3, 10, .air)
        b.fill(47, g + 1, 2, 59, g + 2, 2, .glass)
        b.fill(30, g, 84, 31, g + 1, 85, .barrel)
        b.crates(64, g, 86, width: 2, depth: 2, height: 1)
        for (x, z) in [(10, 40), (40, 40), (64, 40), (94, 40), (10, 54), (94, 54), (52, 80)] {
            b.fill(x, g, z, x, g + 4, z, .steelBeam)
            w.put(x, g + 5, z, .lamp)
        }

        w.spawnsT = (0..<5).map { SpawnPoint(position: Vec3(Float(42 + $0 * 4) + 0.5, Float(g), 88.5), yaw: 0) }
        w.spawnsCT = (0..<5).map { SpawnPoint(position: Vec3(Float(48 + $0 * 2) + 0.5, Float(g), 14.5), yaw: .pi) }
        w.sites = [BombSite(label: "A", center: Vec3(80.5, Float(g), 20.5), radius: 5),
                   BombSite(label: "B", center: Vec3(22.5, Float(g), 20.5), radius: 5)]
        w.zones = [
            MapZone(key: "zone.quay", minX: 62, minZ: 1, maxX: 102, maxZ: 42),
            MapZone(key: "zone.warehouse", minX: 6, minZ: 8, maxX: 38, maxZ: 32),
            MapZone(key: "zone.canal", minX: 1, minZ: 43, maxX: 102, maxZ: 51),
            MapZone(key: "zone.containers", minX: 1, minZ: 52, maxX: 102, maxZ: 78),
            MapZone(key: "zone.tSpawn", minX: 1, minZ: 79, maxX: 102, maxZ: 94),
            MapZone(key: "zone.office", minX: 39, minZ: 1, maxX: 61, maxZ: 42),
            MapZone(key: "zone.westDock", minX: 1, minZ: 33, maxX: 38, maxZ: 42)
        ]
        let fy = Float(g)
        w.holdSpots = [
            [(Vec3(74.5, fy, 14.5), Float.pi), (Vec3(88.5, fy, 21.5), Float.pi + 0.4), (Vec3(68.5, fy, 27.5), Float.pi - 0.3)],
            [(Vec3(9.5, fy + 4, 10.5), Float.pi - 0.3), (Vec3(30.5, fy, 22.5), Float.pi + 0.3), (Vec3(14.5, fy, 26.5), Float.pi)]
        ]
        w.grenadeSpots = [
            GrenadeSpot(team: .terrorist, from: Vec3(81.5, fy, 54.5), radius: 4, target: Vec3(80.5, fy, 36.5), kind: .smokeGrenade),
            GrenadeSpot(team: .terrorist, from: Vec3(23.5, fy, 54.5), radius: 4, target: Vec3(19.5, fy, 34.5), kind: .smokeGrenade)
        ]
        w.dummySpots = [
            DummySpot(position: Vec3(80.5, fy, 20.5), yaw: 0, motion: .strafe(3), armored: true),
            DummySpot(position: Vec3(22.5, fy, 20.5), yaw: 0, motion: .still, armored: true),
            DummySpot(position: Vec3(9.5, fy + 4, 10.5), yaw: 0, motion: .still, armored: false),
            DummySpot(position: Vec3(52.5, fy, 47.5), yaw: 0, motion: .strafe(4), armored: false),
            DummySpot(position: Vec3(36.5, fy, 64.5), yaw: 0, motion: .crouch, armored: true)
        ]
        w.sky = SkyStyle(zenith: Vec3(0.3, 0.45, 0.66), horizon: Vec3(0.8, 0.78, 0.74), sunColor: Vec3(1, 0.88, 0.72),
                         sunDirection: simd_normalize(Vec3(0.6, 0.45, -0.3)), ambient: 0.45, cloudiness: 0.65)
        w.computeLighting()
        return w
    }

    // MARK: - Blocktown Office

    /// Two-storey office for Hostage Rescue: glass partitions, ladders in the lift shafts, a stairwell.
    static func blocktownOffice() -> World {
        let w = World(sizeX: 80, sizeY: 30, sizeZ: 76)
        w.name = "Blocktown Office"
        let b = MapBuilder(world: w)
        let g = 4
        let upper = g + 6
        b.fill(0, 0, 0, 79, 0, 75, .bedrock)
        b.fill(0, 1, 0, 79, g - 2, 75, .stone)
        b.fill(0, g - 1, 0, 79, g - 1, 75, .concrete)
        for i in 0...79 { b.fill(i, g, 0, i, g + 8, 0, .brick); b.fill(i, g, 75, i, g + 8, 75, .brick) }
        for i in 0...75 { b.fill(0, g, i, 0, g + 8, i, .brick); b.fill(79, g, i, 79, g + 8, i, .brick) }
        // Street and pavement in front of the building.
        b.floor(1, 56, 78, 74, y: g - 1, .gravel)
        b.floor(1, 53, 78, 55, y: g - 1, .tiles)
        for x in stride(from: 4, through: 76, by: 8) { w.put(x, g - 1, 64, .clayWhite); w.put(x + 1, g - 1, 64, .clayWhite) }

        // The building shell.
        b.building(10, 8, 70, 50, y: g, height: 11, wall: .officeWall, floor: .carpet, roof: .concrete)
        // Between floors: ceiling tiles below, carpet above.
        b.fill(11, g + 4, 9, 69, g + 4, 49, .ceilingTile)
        b.fill(11, g + 5, 9, 69, g + 5, 49, .carpet)
        // Windows on both floors.
        for x in stride(from: 13, through: 66, by: 4) {
            b.fill(x, g + 1, 50, x + 1, g + 2, 50, .glass)
            b.fill(x, upper + 1, 50, x + 1, upper + 2, 50, .glass)
            b.fill(x, upper + 1, 8, x + 1, upper + 2, 8, .glass)
        }
        for z in stride(from: 12, through: 46, by: 5) { b.fill(70, upper + 1, z, 70, upper + 2, z + 1, .glass) }
        // Entrances: main doors, side door, back door and a broken upstairs window by the fire escape.
        b.fill(36, g, 50, 43, g + 3, 50, .air)
        b.fill(70, g, 30, 70, g + 3, 33, .air)
        b.fill(10, g, 20, 10, g + 3, 22, .air)
        b.fill(19, upper, 50, 21, upper + 2, 50, .air)
        b.ladder(x: 20, z: 51, from: g, to: upper - 1)
        b.fill(18, upper - 1, 51, 22, upper - 1, 52, .metalGrate)
        b.fill(20, upper - 1, 51, 20, upper - 1, 51, .ladder)

        // Lift shafts with ladders between the floors.
        for (sx, sz) in [(34, 26), (58, 38)] {
            b.fill(sx, g, sz, sx + 2, g + 9, sz + 2, .steelBeam)
            b.fill(sx, g, sz, sx + 1, g + 9, sz + 1, .air)
            b.fill(sx, g, sz + 2, sx + 1, g + 2, sz + 2, .air)          // lower door
            b.fill(sx + 2, upper, sz, sx + 2, upper + 2, sz + 1, .air)  // upper door
            b.ladder(x: sx + 1, z: sz, from: g, to: upper - 1)
        }
        // Stairwell along the south wall.
        b.fill(44, g + 4, 45, 54, g + 5, 47, .air)
        b.stairsX(fromX: 44, step: 1, y: g, z0: 45, z1: 47, rise: 6, block: .concrete, slab: .slabStone)
        b.fill(44, upper, 44, 54, upper, 44, .metalGrate)

        // Ground floor: lobby, reception, offices with glass partitions.
        b.fill(30, g, 40, 48, g, 41, .darkPlanks)                       // reception desk
        b.fill(11, g, 28, 32, g + 3, 28, .officeWall)
        b.fill(18, g, 28, 20, g + 2, 28, .air)
        b.fill(24, g + 1, 28, 30, g + 2, 28, .glass)
        b.fill(48, g, 9, 48, g + 3, 34, .officeWall)
        b.fill(48, g, 16, 48, g + 2, 18, .air)
        b.fill(48, g, 26, 48, g + 2, 28, .air)
        b.fill(48, g + 1, 20, 48, g + 2, 24, .glass)
        for (x, z) in [(14, 12), (22, 12), (14, 20), (54, 12), (62, 12), (54, 22), (62, 22)] {
            b.fill(x, g, z, x + 2, g, z + 1, .darkPlanks)
            w.put(x + 1, g + 1, z, .metal)
        }
        b.crates(60, g, 44, width: 2, depth: 2, height: 2)
        b.lampsAlongCeiling(14, 12, 66, 46, y: g + 3, spacing: 8)

        // Upper floor: open plan, conference room with the hostages.
        b.fill(52, upper, 9, 52, upper + 3, 26, .officeWall)
        b.fill(53, upper, 26, 69, upper + 3, 26, .officeWall)
        b.fill(52, upper, 16, 52, upper + 2, 18, .air)
        b.fill(60, upper, 26, 62, upper + 2, 26, .air)
        b.fill(52, upper + 1, 20, 52, upper + 2, 24, .glass)
        b.fill(56, upper, 14, 65, upper, 20, .darkPlanks)                 // conference table
        // Maintenance hatch: a ladder from the east offices straight up into the conference room.
        b.fill(68, g + 4, 24, 68, g + 5, 24, .air)
        b.ladder(x: 68, z: 24, from: g, to: upper - 1)
        for x in stride(from: 14, through: 46, by: 8) {
            for z in stride(from: 12, through: 40, by: 10) {
                b.fill(x, upper, z, x + 3, upper, z + 1, .darkPlanks)
                b.fill(x - 1, upper, z + 2, x + 4, upper + 1, z + 2, .glass)
            }
        }
        b.lampsAlongCeiling(14, 12, 66, 46, y: g + 10, spacing: 8)

        // Street props: parked vans, benches, lamp posts.
        for (x, z, block) in [(8, 60, Block.clayRed), (30, 68, .clayBlue), (58, 60, .clayWhite)] {
            b.fill(x, g, z, x + 4, g + 1, z + 2, block)
            b.fill(x + 3, g + 2, z, x + 4, g + 2, z + 2, .glass)
        }
        for x in stride(from: 6, through: 74, by: 12) { b.fill(x, g, 54, x, g + 3, 54, .steelBeam); w.put(x, g + 4, 54, .lamp) }

        w.spawnsT = (0..<5).map { SpawnPoint(position: Vec3(Float(14 + $0 * 3) + 0.5, Float(g), 14.5), yaw: .pi) }
        w.spawnsCT = (0..<5).map { SpawnPoint(position: Vec3(Float(30 + $0 * 4) + 0.5, Float(g), 66.5), yaw: 0) }
        w.hostageSpots = [Vec3(55.5, Float(upper), 12.5), Vec3(66.5, Float(upper), 12.5), Vec3(55.5, Float(upper), 23.5), Vec3(66.5, Float(upper), 22.5)]
        w.rescueZones = [MapZone(key: "zone.rescue", minX: 26, minZ: 62, maxX: 52, maxZ: 72)]
        w.zones = [
            MapZone(key: "zone.street", minX: 1, minZ: 51, maxX: 78, maxZ: 74),
            MapZone(key: "zone.lobby", minX: 11, minZ: 29, maxX: 47, maxZ: 49),
            MapZone(key: "zone.backOffices", minX: 11, minZ: 9, maxX: 47, maxZ: 27),
            MapZone(key: "zone.eastOffices", minX: 49, minZ: 9, maxX: 69, maxZ: 49),
            MapZone(key: "zone.westAlley", minX: 1, minZ: 1, maxX: 9, maxZ: 50),
            MapZone(key: "zone.eastAlley", minX: 71, minZ: 1, maxX: 78, maxZ: 50)
        ]
        let fy = Float(g)
        w.holdSpots = [[(Vec3(50.5, Float(upper), 20.5), Float.pi / 2), (Vec3(60.5, Float(upper), 30.5), 0), (Vec3(40.5, fy, 44.5), 0)]]
        w.dummySpots = [
            DummySpot(position: Vec3(38.5, fy, 36.5), yaw: 0, motion: .strafe(3), armored: true),
            DummySpot(position: Vec3(60.5, Float(upper), 30.5), yaw: 0, motion: .still, armored: false),
            DummySpot(position: Vec3(24.5, fy, 20.5), yaw: 0, motion: .crouch, armored: true),
            DummySpot(position: Vec3(40.5, fy, 60.5), yaw: 0, motion: .strafe(4), armored: false)
        ]
        w.sky = SkyStyle(zenith: Vec3(0.2, 0.36, 0.7), horizon: Vec3(0.86, 0.8, 0.74), sunColor: Vec3(1, 0.9, 0.78),
                         sunDirection: simd_normalize(Vec3(0.3, 0.7, 0.5)), ambient: 0.45, cloudiness: 0.4)
        w.computeLighting()
        return w
    }

    // MARK: - Jungle Ruins

    /// Overgrown temple for Bomb Defusal: paths carved through the forest, a stream across mid.
    static func jungleRuins() -> World {
        let w = World(sizeX: 96, sizeY: 34, sizeZ: 96)
        w.name = "Jungle Ruins"
        let b = MapBuilder(world: w)
        let g = 5, top = g + 8
        b.fill(0, 0, 0, 95, 0, 95, .bedrock)
        b.fill(0, 1, 0, 95, g - 2, 95, .dirt)
        b.fill(0, g - 1, 0, 95, g - 1, 95, .grass)
        // The forest mass that the paths are cut out of.
        for z in 0..<96 {
            for x in 0..<96 {
                let h = Hash.unit(x / 5, z / 5, seed: 31)
                for y in g...top {
                    let block: Block = y > top - 3 || h > 0.55 ? .jungleLeaves : (Hash.unit(x, y, z, seed: 3) > 0.7 ? .mossStone : .log)
                    w.put(x, y, z, block)
                }
            }
        }
        b.carve(36, 80, 60, 94, from: g)        // T spawn clearing
        b.carve(36, 2, 60, 12, from: g)         // CT spawn camp
        b.carve(62, 8, 90, 34, from: g)         // A temple court
        b.carve(6, 10, 32, 34, from: g)         // B shrine
        b.carve(42, 12, 54, 80, from: g)        // mid
        b.carve(72, 34, 80, 80, from: g)        // east path
        b.carve(60, 76, 80, 82, from: g)
        b.tunnel(14, 34, 22, 84, from: g, height: 4)   // west path under the canopy
        b.tunnel(22, 78, 36, 84, from: g, height: 4)
        b.carve(54, 58, 72, 63, from: g)        // mid to east
        b.tunnel(22, 54, 42, 59, from: g, height: 4)   // mid to west
        b.carve(60, 4, 64, 12, from: g)
        b.carve(32, 4, 36, 12, from: g)
        b.carve(30, 4, 66, 7, from: g)
        // Ground of the clearings.
        b.floor(42, 12, 54, 80, y: g - 1, .mud)
        for z in stride(from: 14, through: 78, by: 2) { b.floor(47, z, 49, z, y: g - 1, .cobble) }
        b.floor(14, 34, 22, 84, y: g - 1, .mossStone)
        // Stream across mid and the east path.
        b.fill(30, g - 1, 46, 85, g - 1, 48, .water)
        b.fill(30, g - 2, 46, 85, g - 2, 48, .mud)
        b.floor(46, 46, 49, 48, y: g - 1, .darkPlanks)

        // A: stepped temple in the court, the site on its top terrace.
        b.fill(70, g, 14, 84, g, 30, .mossStone)
        b.fill(72, g + 1, 16, 82, g + 1, 28, .mossStone)
        b.fill(74, g + 2, 18, 80, g + 2, 26, .cobble)
        for (x, z) in [(70, 14), (84, 14), (70, 30), (84, 30)] { b.fill(x, g + 1, z, x, g + 5, z, .mossStone); w.put(x, g + 6, z, .lamp) }
        b.fill(74, g + 3, 18, 74, g + 4, 18, .mossStone)
        b.fill(80, g + 3, 26, 80, g + 4, 26, .mossStone)
        b.crates(64, g, 24, width: 2, depth: 2, height: 2)
        b.fill(86, g, 10, 87, g + 1, 11, .barrel)
        b.ring(77, 22, radius: 3, y: g + 2, block: .paintRed)
        b.letters("A", x: 75, top: g + 7, z: 9, block: .paintRed)

        // B: ruined shrine with broken pillars and a pool.
        for (x, z) in [(10, 14), (28, 14), (10, 30), (28, 30), (19, 14)] { b.fill(x, g, z, x + 1, g + (x + z) % 4 + 2, z + 1, .mossStone) }
        b.fill(16, g - 1, 24, 22, g - 1, 28, .water)
        b.fill(16, g - 2, 24, 22, g - 2, 28, .mossStone)
        b.fill(12, g, 18, 14, g + 1, 20, .mossStone)
        b.crates(25, g, 20, width: 2, depth: 2, height: 1)
        b.ring(19, 21, radius: 4, y: g - 1, block: .paintBlue)
        b.letters("B", x: 17, top: g + 7, z: 9, block: .paintBlue)

        // Trees and ruins in the open areas.
        for (x, z) in [(40, 86), (56, 90), (44, 66), (52, 26), (88, 30), (8, 32), (40, 6), (58, 4)] {
            b.tree(x, g, z, height: 5 + (x + z) % 3, leaves: .jungleLeaves)
        }
        for (x, z) in [(45, 40), (51, 60), (75, 66), (76, 44), (18, 64), (18, 44)] {
            b.fill(x, g, z, x + 1, g + 1, z, .mossStone)
        }
        b.lampsAlongCeiling(16, 38, 20, 82, y: g + 3, spacing: 8)
        for (x, z) in [(44, 82), (52, 82), (44, 12), (52, 12), (62, 60), (34, 56)] { w.put(x, g + 4, z, .lamp) }

        w.spawnsT = (0..<5).map { SpawnPoint(position: Vec3(Float(40 + $0 * 4) + 0.5, Float(g), 88.5), yaw: 0) }
        w.spawnsCT = (0..<5).map { SpawnPoint(position: Vec3(Float(40 + $0 * 4) + 0.5, Float(g), 8.5), yaw: .pi) }
        w.sites = [BombSite(label: "A", center: Vec3(77.5, Float(g + 3), 22.5), radius: 4.5),
                   BombSite(label: "B", center: Vec3(19.5, Float(g), 20.5), radius: 5)]
        w.zones = [
            MapZone(key: "zone.temple", minX: 62, minZ: 8, maxX: 90, maxZ: 34),
            MapZone(key: "zone.shrine", minX: 6, minZ: 10, maxX: 32, maxZ: 34),
            MapZone(key: "zone.mid", minX: 42, minZ: 12, maxX: 54, maxZ: 79),
            MapZone(key: "zone.eastPath", minX: 55, minZ: 35, maxX: 80, maxZ: 82),
            MapZone(key: "zone.canopy", minX: 14, minZ: 35, maxX: 41, maxZ: 84),
            MapZone(key: "zone.tSpawn", minX: 36, minZ: 80, maxX: 60, maxZ: 94),
            MapZone(key: "zone.ctSpawn", minX: 30, minZ: 2, maxX: 66, maxZ: 11)
        ]
        let fy = Float(g)
        w.holdSpots = [
            [(Vec3(77.5, fy + 3, 19.5), Float.pi), (Vec3(66.5, fy, 12.5), Float.pi + 0.5), (Vec3(88.5, fy, 20.5), Float.pi - 0.4)],
            [(Vec3(12.5, fy, 16.5), Float.pi - 0.3), (Vec3(29.5, fy, 22.5), Float.pi + 0.4), (Vec3(19.5, fy, 13.5), Float.pi)]
        ]
        w.grenadeSpots = [
            GrenadeSpot(team: .terrorist, from: Vec3(76.5, fy, 50.5), radius: 4, target: Vec3(76.5, fy, 33.5), kind: .smokeGrenade),
            GrenadeSpot(team: .terrorist, from: Vec3(18.5, fy, 50.5), radius: 4, target: Vec3(18.5, fy, 34.5), kind: .smokeGrenade)
        ]
        w.dummySpots = [
            DummySpot(position: Vec3(77.5, fy + 3, 22.5), yaw: 0, motion: .still, armored: true),
            DummySpot(position: Vec3(19.5, fy, 20.5), yaw: 0, motion: .strafe(3), armored: false),
            DummySpot(position: Vec3(48.5, fy, 36.5), yaw: 0, motion: .strafe(3), armored: true),
            DummySpot(position: Vec3(76.5, fy, 60.5), yaw: 0, motion: .crouch, armored: false),
            DummySpot(position: Vec3(18.5, fy, 60.5), yaw: 0, motion: .still, armored: false)
        ]
        w.sky = SkyStyle(zenith: Vec3(0.28, 0.5, 0.62), horizon: Vec3(0.78, 0.86, 0.74), sunColor: Vec3(1, 0.93, 0.75),
                         sunDirection: simd_normalize(Vec3(0.2, 0.85, 0.3)), ambient: 0.4, cloudiness: 0.55)
        w.computeLighting()
        return w
    }

    // MARK: - Pixel Arena

    /// Small symmetric arena for Team Deathmatch and Arms Race.
    static func pixelArena() -> World {
        let size = 64
        let w = World(sizeX: size, sizeY: 24, sizeZ: size)
        w.name = "Pixel Arena"
        let b = MapBuilder(world: w)
        let g = 3, m = size - 1
        b.fill(0, 0, 0, m, 0, m, .bedrock)
        b.fill(0, 1, 0, m, g - 2, m, .stone)
        for z in 0...m {
            for x in 0...m {
                let checker = (x / 4 + z / 4) % 2 == 0
                let half: Block = z < size / 2 ? .arenaBlue : .arenaOrange
                w.put(x, g - 1, z, checker ? .arenaWhite : half)
            }
        }
        for i in 0...m {
            for (x, z) in [(i, 0), (i, m), (0, i), (m, i)] {
                let block: Block = z < size / 2 && !(z == m) ? .arenaBlue : .arenaOrange
                b.fill(x, g, z, x, g + 8, z, i % 6 == 0 ? .lamp : block)
            }
        }
        // Central tower with four ladders and a ring of slabs around it.
        b.fill(28, g, 28, 35, g + 3, 35, .arenaWhite)
        for (x, z) in [(31, 27), (32, 36), (27, 32), (36, 31)] { b.ladder(x: x, z: z, from: g, to: g + 3) }
        w.put(31, g + 8, 31, .lamp)
        // Mirrored cover: pillars, low walls and side platforms with stairs.
        for (x, z) in [(14, 14), (49, 14), (14, 49), (49, 49)] {
            b.fill(x - 1, g, z - 1, x + 1, g + 4, z + 1, z < 32 ? .arenaBlue : .arenaOrange)
            w.put(x, g + 5, z, .lamp)
        }
        for (x0, z) in [(20, 20), (36, 20), (20, 43), (36, 43)] {
            b.fill(x0, g, z, x0 + 7, g + 1, z, .arenaWhite)
            b.fill(x0 + 3, g, z, x0 + 4, g + 1, z, .glass)
        }
        for side in [0, 1] {
            let x0 = side == 0 ? 3 : 54
            b.fill(x0, g, 24, x0 + 6, g + 2, 39, .arenaWhite)
            b.stairsX(fromX: side == 0 ? 15 : 48, step: side == 0 ? -1 : 1, y: g, z0: 30, z1: 33, rise: 3, block: .arenaWhite, slab: .slabStone)
            b.fill(x0, g + 3, 24, x0 + 6, g + 3, 24, .glass)
            b.fill(x0, g + 3, 39, x0 + 6, g + 3, 39, .glass)
        }
        b.crates(30, g, 10, width: 4, depth: 2, height: 1)
        b.crates(30, g, 52, width: 4, depth: 2, height: 1)
        b.crates(8, g, 8, width: 2, depth: 2, height: 2)
        b.crates(54, g, 54, width: 2, depth: 2, height: 2)
        b.crates(54, g, 8, width: 2, depth: 2, height: 1)
        b.crates(8, g, 54, width: 2, depth: 2, height: 1)

        let fy = Float(g)
        w.spawnsCT = [(8, 4), (20, 4), (32, 4), (44, 4), (56, 4), (4, 16), (60, 16), (32, 16)].map {
            SpawnPoint(position: Vec3(Float($0.0) + 0.5, fy, Float($0.1) + 0.5), yaw: .pi)
        }
        w.spawnsT = [(8, 59), (20, 59), (32, 59), (44, 59), (56, 59), (4, 47), (60, 47), (32, 47)].map {
            SpawnPoint(position: Vec3(Float($0.0) + 0.5, fy, Float($0.1) + 0.5), yaw: 0)
        }
        w.zones = [
            MapZone(key: "zone.blueBase", minX: 1, minZ: 1, maxX: 62, maxZ: 18),
            MapZone(key: "zone.orangeBase", minX: 1, minZ: 45, maxX: 62, maxZ: 62),
            MapZone(key: "zone.tower", minX: 24, minZ: 24, maxX: 39, maxZ: 39),
            MapZone(key: "zone.westDeck", minX: 1, minZ: 19, maxX: 23, maxZ: 44),
            MapZone(key: "zone.eastDeck", minX: 40, minZ: 19, maxX: 62, maxZ: 44)
        ]
        w.hills = [BombSite(label: "A", center: Vec3(31.5, fy + 4, 31.5), radius: 4.5),
                   BombSite(label: "B", center: Vec3(6.5, fy + 3, 31.5), radius: 4.5),
                   BombSite(label: "C", center: Vec3(57.5, fy + 3, 31.5), radius: 4.5)]
        w.dummySpots = [
            DummySpot(position: Vec3(31.5, fy + 4, 31.5), yaw: 0, motion: .still, armored: true),
            DummySpot(position: Vec3(14.5, fy, 32.5), yaw: 0, motion: .strafe(3), armored: false),
            DummySpot(position: Vec3(49.5, fy, 32.5), yaw: 0, motion: .strafe(3), armored: false),
            DummySpot(position: Vec3(32.5, fy, 22.5), yaw: 0, motion: .crouch, armored: true)
        ]
        w.sky = SkyStyle(zenith: Vec3(0.12, 0.1, 0.3), horizon: Vec3(0.55, 0.3, 0.6), sunColor: Vec3(1, 0.7, 0.9),
                         sunDirection: simd_normalize(Vec3(0.4, 0.75, 0.2)), ambient: 0.55, cloudiness: 0.2)
        w.computeLighting()
        return w
    }
}
// swiftlint:enable function_body_length
