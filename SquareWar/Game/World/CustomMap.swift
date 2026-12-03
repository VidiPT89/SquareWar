//
//  CustomMap.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import Observation
import simd

/// The sky of a map made in the editor.
nonisolated enum CustomSky: String, Codable, CaseIterable, Identifiable, Sendable {
    case day, sunset, night
    var id: String { rawValue }
    var titleKey: String { "editor.sky.\(rawValue)" }

    var style: SkyStyle {
        switch self {
        case .day:
            SkyStyle(zenith: Vec3(0.24, 0.47, 0.82), horizon: Vec3(0.85, 0.82, 0.74), sunColor: Vec3(1, 0.95, 0.85),
                     sunDirection: simd_normalize(Vec3(0.45, 0.8, 0.35)), ambient: 0.45, cloudiness: 0.4)
        case .sunset:
            SkyStyle(zenith: Vec3(0.16, 0.22, 0.48), horizon: Vec3(0.98, 0.58, 0.4), sunColor: Vec3(1, 0.7, 0.45),
                     sunDirection: simd_normalize(Vec3(-0.6, 0.35, 0.5)), ambient: 0.45, cloudiness: 0.3)
        case .night:
            SkyStyle(zenith: Vec3(0.03, 0.04, 0.1), horizon: Vec3(0.12, 0.14, 0.24), sunColor: Vec3(0.6, 0.65, 0.85),
                     sunDirection: simd_normalize(Vec3(0.3, 0.7, -0.4)), ambient: 0.3, cloudiness: 0.2)
        }
    }
}

/// A map built in the editor: 64 × 24 × 64 blocks, spawn points for each side and, optionally, two bomb sites.
nonisolated struct CustomMap: Codable, Identifiable, Equatable, Sendable {
    static let sizeX = 64, sizeY = 24, sizeZ = 64
    /// Height of the ground a new map starts with.
    static let ground = 3

    var id = UUID()
    var name: String
    var edited = Date()
    var sky: CustomSky = .day
    /// Every block, run-length encoded as (count, block) pairs, x fastest, then z, then y.
    var cells: Data
    var spawnsT: [[Int]] = []
    var spawnsCT: [[Int]] = []
    var siteA: [Int]?
    var siteB: [Int]?

    var hasSites: Bool { siteA != nil && siteB != nil }

    /// A flat field of grass to start from.
    static func blank(name: String) -> CustomMap {
        var blocks = [UInt8](repeating: Block.air.rawValue, count: sizeX * sizeY * sizeZ)
        for y in 0..<ground {
            let block: Block = y == 0 ? .bedrock : (y == ground - 1 ? .grass : .dirt)
            for z in 0..<sizeZ { for x in 0..<sizeX { blocks[index(x, y, z)] = block.rawValue } }
        }
        return CustomMap(name: name, cells: encode(blocks))
    }

    static func index(_ x: Int, _ y: Int, _ z: Int) -> Int { x + z * sizeX + y * sizeX * sizeZ }

    static func encode(_ blocks: [UInt8]) -> Data {
        var out = Data()
        out.reserveCapacity(blocks.count / 8)
        var i = 0
        while i < blocks.count {
            let value = blocks[i]
            var run = 1
            while i + run < blocks.count && blocks[i + run] == value && run < 255 { run += 1 }
            out.append(UInt8(run))
            out.append(value)
            i += run
        }
        return out
    }

    static func decode(_ data: Data) -> [UInt8] {
        let total = sizeX * sizeY * sizeZ
        var blocks = [UInt8]()
        blocks.reserveCapacity(total)
        let bytes = [UInt8](data)
        var i = 0
        while i + 1 < bytes.count && blocks.count < total {
            blocks.append(contentsOf: repeatElement(bytes[i + 1], count: Int(bytes[i])))
            i += 2
        }
        if blocks.count < total { blocks.append(contentsOf: repeatElement(Block.air.rawValue, count: total - blocks.count)) }
        return Array(blocks.prefix(total))
    }

    var blocks: [UInt8] { Self.decode(cells) }

    /// Spawn points to use: the ones placed, or a row along each end of the map when fewer than five were placed.
    func spawns(_ team: Team, in world: World) -> [SpawnPoint] {
        let placed = (team == .terrorist ? spawnsT : spawnsCT).filter { $0.count == 3 }
        if placed.count >= 1 {
            return placed.map { SpawnPoint(position: Vec3(Float($0[0]) + 0.5, Float($0[1]), Float($0[2]) + 0.5), yaw: team == .terrorist ? 0 : .pi) }
        }
        let z = team == .terrorist ? Self.sizeZ - 5 : 4
        return (0..<5).compactMap { i in
            let x = 22 + i * 5
            guard let y = Self.standingHeight(x: x, z: z, in: world) else { return nil }
            return SpawnPoint(position: Vec3(Float(x) + 0.5, Float(y), Float(z) + 0.5), yaw: team == .terrorist ? 0 : .pi)
        }
    }

    /// The first open space with room to stand, from the top down.
    static func standingHeight(x: Int, z: Int, in world: World) -> Int? {
        for y in stride(from: sizeY - 3, through: 1, by: -1) where world.isSolid(x, y - 1, z) {
            if !world.isSolid(x, y, z) && !world.isSolid(x, y + 1, z) { return y }
        }
        return nil
    }

    /// Builds the playable world.
    func makeWorld() -> World {
        let w = World(sizeX: Self.sizeX, sizeY: Self.sizeY, sizeZ: Self.sizeZ)
        w.name = name
        let source = blocks
        for y in 0..<Self.sizeY {
            for z in 0..<Self.sizeZ {
                for x in 0..<Self.sizeX {
                    let raw = source[Self.index(x, y, z)]
                    if raw != Block.air.rawValue, let block = Block(rawValue: raw) { w.put(x, y, z, block) }
                }
            }
        }
        w.spawnsT = spawns(.terrorist, in: w)
        w.spawnsCT = spawns(.counterTerrorist, in: w)
        if let a = siteA, let b = siteB, a.count == 3, b.count == 3 {
            w.sites = [BombSite(label: "A", center: Vec3(Float(a[0]) + 0.5, Float(a[1]), Float(a[2]) + 0.5), radius: 4.5),
                       BombSite(label: "B", center: Vec3(Float(b[0]) + 0.5, Float(b[1]), Float(b[2]) + 0.5), radius: 4.5)]
        }
        let middle = Self.standingHeight(x: Self.sizeX / 2, z: Self.sizeZ / 2, in: w) ?? Self.ground
        w.hills = [BombSite(label: "A", center: Vec3(Float(Self.sizeX) / 2, Float(middle), Float(Self.sizeZ) / 2), radius: 5)]
            + w.sites.enumerated().map { i, s in BombSite(label: i == 0 ? "B" : "C", center: s.center, radius: 4.5) }
        w.sky = sky.style
        w.computeLighting()
        w.buildNav()
        return w
    }

    /// Takes the blocks back from a world being edited.
    mutating func capture(_ world: World) {
        var out = [UInt8](repeating: 0, count: Self.sizeX * Self.sizeY * Self.sizeZ)
        for y in 0..<Self.sizeY {
            for z in 0..<Self.sizeZ {
                for x in 0..<Self.sizeX { out[Self.index(x, y, z)] = world.block(x, y, z).rawValue }
            }
        }
        cells = Self.encode(out)
        edited = Date()
    }
}

/// The maps made in the editor, one JSON file each in Application Support.
@Observable
final class CustomMapStore {
    static let shared = CustomMapStore()

    private(set) var maps: [CustomMap] = []
    /// Replaces the folder in tests.
    var folderOverride: URL?

    private init() { reload() }

    private var folder: URL {
        if let folderOverride { return folderOverride }
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return base.appendingPathComponent("CustomMaps", isDirectory: true)
    }

    private func url(_ id: UUID) -> URL { folder.appendingPathComponent("\(id.uuidString).json") }

    /// A copy of the map named after it, to send to someone else.
    func shareFile(for map: CustomMap) -> URL? {
        let safe = map.name.components(separatedBy: CharacterSet(charactersIn: "/\\:?*\"<>|")).joined()
        let target = FileManager.default.temporaryDirectory.appendingPathComponent("\(safe.isEmpty ? "Map" : safe).squarewarmap.json")
        guard let data = try? JSONEncoder().encode(map), (try? data.write(to: target, options: .atomic)) != nil else { return nil }
        return target
    }

    /// Adds a map someone sent: always as a new map, so nothing of ours is overwritten.
    @discardableResult
    func importMap(from data: Data) -> CustomMap? {
        guard var map = try? JSONDecoder().decode(CustomMap.self, from: data), CustomMap.decode(map.cells).count == CustomMap.sizeX * CustomMap.sizeY * CustomMap.sizeZ else { return nil }
        map.id = UUID()
        map.edited = Date()
        save(map)
        return map
    }

    func reload() {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        let decoder = JSONDecoder()
        maps = files.filter { $0.pathExtension == "json" }
            .compactMap { try? decoder.decode(CustomMap.self, from: Data(contentsOf: $0)) }
            .sorted { $0.edited > $1.edited }
    }

    func map(_ id: UUID) -> CustomMap? { maps.first { $0.id == id } }

    func save(_ map: CustomMap) {
        saveLocal(map)
        CloudSync.shared.pushMap(map)
    }

    /// Saves on this device only (a map that came from iCloud).
    func saveLocal(_ map: CustomMap) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(map) { try? data.write(to: url(map.id), options: .atomic) }
        if let i = maps.firstIndex(where: { $0.id == map.id }) { maps[i] = map } else { maps.insert(map, at: 0) }
        maps.sort { $0.edited > $1.edited }
    }

    @discardableResult
    func create(name: String) -> CustomMap {
        let map = CustomMap.blank(name: name)
        save(map)
        return map
    }

    func duplicate(_ map: CustomMap) {
        var copy = map
        copy.id = UUID()
        copy.name = L10n.format("editor.copyOf", map.name)
        copy.edited = Date()
        save(copy)
    }

    func delete(_ map: CustomMap) {
        removeLocal(map.id)
        CloudSync.shared.deleteMap(map.id)
    }

    func removeLocal(_ id: UUID) {
        try? FileManager.default.removeItem(at: url(id))
        maps.removeAll { $0.id == id }
    }

    /// A name for a new map that is not taken yet.
    func nextName() -> String {
        var n = maps.count + 1
        while maps.contains(where: { $0.name == L10n.format("editor.defaultName", n) }) { n += 1 }
        return L10n.format("editor.defaultName", n)
    }
}
