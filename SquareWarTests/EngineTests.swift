//
//  EngineTests.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Testing
import Foundation
import simd
@testable import SquareWar

struct RaycastTests {
    @Test func ray_hitsTheFirstSolidBlockAlongX() {
        let solid: (Int, Int, Int) -> Bool = { x, y, z in x == 5 && y == 0 && z == 0 }
        let hit = VoxelRaycast.first(origin: Vec3(0.5, 0.5, 0.5), direction: Vec3(1, 0, 0), maxDistance: 20, isSolid: solid)
        #expect(hit?.block == BlockPos(5, 0, 0))
        #expect(abs((hit?.distance ?? 0) - 4.5) < 0.001)
        #expect(hit?.normal == SIMD3<Int>(-1, 0, 0))
    }

    @Test func ray_stopsAtMaxDistance() {
        let hit = VoxelRaycast.first(origin: .zero, direction: Vec3(0, 0, -1), maxDistance: 3) { _, _, z in z == -10 }
        #expect(hit == nil)
    }

    @Test func ray_diagonalVisitsBlocksInOrder() {
        var distances: [Float] = []
        VoxelRaycast.traverse(origin: Vec3(0.5, 0.5, 0.5), direction: Vec3(1, 1, 0), maxDistance: 10,
                              isSolid: { _, _, _ in true }) { hit in
            distances.append(hit.distance)
            return distances.count < 6
        }
        #expect(distances == distances.sorted())
    }

    @Test func boxIntersection_returnsEntryDistance() {
        let t = VoxelRaycast.intersect(origin: Vec3(0, 0, 0), direction: Vec3(0, 0, -1), boxMin: Vec3(-1, -1, -6), boxMax: Vec3(1, 1, -4))
        #expect(abs((t ?? 0) - 4) < 0.001)
    }
}

struct MesherTests {
    @Test func singleBlock_hasSixFaces() {
        var grid = VoxelGrid(sizeX: 16, sizeY: 16, sizeZ: 16)
        grid.blocks[grid.index(8, 8, 8)] = Block.stone.rawValue
        grid.computeLighting()
        let mesh = ChunkMesher.mesh(world: grid, chunk: BlockPos(0, 0, 0))
        #expect(mesh.opaqueVertices.count == 24)
        #expect(mesh.opaqueIndices.count == 36)
    }

    @Test func touchingBlocks_hideSharedFaces() {
        var grid = VoxelGrid(sizeX: 16, sizeY: 16, sizeZ: 16)
        grid.blocks[grid.index(8, 8, 8)] = Block.stone.rawValue
        grid.blocks[grid.index(9, 8, 8)] = Block.stone.rawValue
        grid.computeLighting()
        let mesh = ChunkMesher.mesh(world: grid, chunk: BlockPos(0, 0, 0))
        #expect(mesh.opaqueIndices.count == 10 * 6)
    }

    @Test func glass_goesToTheTranslucentMesh() {
        var grid = VoxelGrid(sizeX: 16, sizeY: 16, sizeZ: 16)
        grid.blocks[grid.index(4, 4, 4)] = Block.glass.rawValue
        grid.computeLighting()
        let mesh = ChunkMesher.mesh(world: grid, chunk: BlockPos(0, 0, 0))
        #expect(mesh.opaqueIndices.isEmpty)
        #expect(!mesh.translucentIndices.isEmpty)
    }
}

struct CombatTests {
    @Test func zoneMultipliers() {
        #expect(HitZone.head.multiplier == 4)
        #expect(HitZone.stomach.multiplier == 1.25)
        #expect(HitZone.legs.multiplier == 0.75)
        #expect(!HitZone.legs.armoured)
    }

    @Test func ak47_headshotKillsThroughHelmet() {
        let spec = WeaponID.ak47.spec
        let dealt = spec.damage * HitZone.head.multiplier * spec.armorPenetration
        #expect(dealt >= 100)
    }

    @Test func dummy_isHitInTheHeadFromTheFront() {
        let d = Dummy(spot: DummySpot(position: Vec3(0, 0, -10), yaw: 0, motion: .still, armored: false), index: 0)
        let headHeight = SoldierShape.parts(crouch: 0).first { $0.zone == .head }!.center.y
        let hit = d.intersect(origin: Vec3(0, headHeight, 0), direction: Vec3(0, 0, -1))
        #expect(hit?.zone == .head)
    }

    @Test func recoil_climbsAndIsDeterministic() {
        let spec = WeaponID.ak47.spec
        #expect(spec.recoil(after: 0).y == 0)
        #expect(spec.recoil(after: 8).y > spec.recoil(after: 2).y)
        #expect(spec.recoil(after: 5) == spec.recoil(after: 5))
    }

    @Test func everyWeapon_hasSaneStats() {
        for id in WeaponID.allCases {
            let spec = id.spec
            #expect(spec.price >= 0)
            if spec.category != .knife && spec.category != .grenade && spec.category != .objective {
                #expect(spec.damage > 0, "\(id)")
                #expect(spec.magazine > 0, "\(id)")
                #expect(spec.fireInterval > 0, "\(id)")
            }
        }
    }
}

struct LocalizationTests {
    /// The compiled tables shipped inside the app, one per language.
    private func table(_ language: String) throws -> [String: String] {
        let url = try #require(Bundle.main.url(forResource: "Localizable", withExtension: "strings", subdirectory: nil, localization: language))
        return try #require(NSDictionary(contentsOf: url) as? [String: String])
    }

    @Test func bothLanguages_haveTheSameKeys() throws {
        let en = try table("en")
        let pt = try table("pt-PT")
        #expect(!en.isEmpty)
        #expect(Set(en.keys) == Set(pt.keys))
        for (key, value) in pt { #expect(!value.isEmpty, "\(key)") }
    }

    @Test func gameKeys_exist() throws {
        let keys = Set(try table("pt-PT").keys)
        let needed = GameMode.allCases.map { "mode.\($0.rawValue)" } + MapID.allCases.map(\.titleKey)
        for key in needed { #expect(keys.contains(key), "\(key)") }
    }
}


struct SaveFileTests {
    private func tempFolder() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("SaveFileTests-\(UUID().uuidString)", isDirectory: true)
    }

    @Test func save_roundTripsWithVersion() throws {
        let folder = tempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        var stats = PlayerStats()
        stats.kills = 42
        stats.bestKillStreak = 7
        #expect(SaveFile.save(stats, name: "stats", in: folder))
        let loaded = SaveFile.load(PlayerStats.self, name: "stats", in: folder)
        #expect(loaded == stats)
        let raw = try String(contentsOf: try #require(SaveFile.url("stats", in: folder)), encoding: .utf8)
        #expect(raw.contains("\"version\":\(SaveFile.currentVersion)"))
    }

    @Test func load_readsFilesFromBeforeVersioning() throws {
        let folder = tempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        var stats = PlayerStats()
        stats.matchesPlayed = 3
        try JSONEncoder().encode(stats).write(to: try #require(SaveFile.url("stats", in: folder)))
        #expect(SaveFile.load(PlayerStats.self, name: "stats", in: folder)?.matchesPlayed == 3)
    }

    @Test func load_recoversFromTheBackupAndKeepsTheBrokenFile() throws {
        let folder = tempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        var first = PlayerStats()
        first.kills = 10
        var second = PlayerStats()
        second.kills = 11
        SaveFile.save(first, name: "stats", in: folder)
        SaveFile.save(second, name: "stats", in: folder)
        let main = try #require(SaveFile.url("stats", in: folder))
        try Data("{ not json".utf8).write(to: main)
        #expect(SaveFile.load(PlayerStats.self, name: "stats", in: folder)?.kills == 10)
        let corrupt = try #require(SaveFile.url("stats", suffix: ".corrupt", in: folder))
        #expect(FileManager.default.fileExists(atPath: corrupt.path))
    }

    @Test func delete_removesSaveAndBackup() throws {
        let folder = tempFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        SaveFile.save(PlayerStats(), name: "stats", in: folder)
        SaveFile.save(PlayerStats(), name: "stats", in: folder)
        SaveFile.delete(name: "stats", in: folder)
        #expect(SaveFile.load(PlayerStats.self, name: "stats", in: folder) == nil)
    }
}

@MainActor
struct CloudSyncTests {
    @Test func adoptsOnlyACopyThatWentFurther() {
        let store = MemoryKeyValueStore()
        let sync = CloudSync(store: store)
        var stats = PlayerStats()
        stats.matchesPlayed = 12
        sync.write(stats, key: "stats", progress: CloudSync.progress(of: stats))
        // A fresh device takes it.
        let fresh: PlayerStats? = sync.newer(key: "stats", than: CloudSync.progress(of: PlayerStats()))
        #expect(fresh?.matchesPlayed == 12)
        // A device that played more keeps its own.
        var ahead = PlayerStats()
        ahead.matchesPlayed = 20
        let kept: PlayerStats? = sync.newer(key: "stats", than: CloudSync.progress(of: ahead))
        #expect(kept == nil)
        sync.erase()
        let gone: PlayerStats? = sync.newer(key: "stats", than: 0)
        #expect(gone == nil)
    }

    @Test func unreadableCopiesAreIgnored() {
        let store = MemoryKeyValueStore()
        store.set(Data("not json".utf8), forKey: "progress")
        let copy: ProgressData? = CloudSync(store: store).newer(key: "progress", than: 0)
        #expect(copy == nil)
    }
}

struct AmbienceTests {
    @Test(arguments: [AmbienceKind.wind, .coldWind, .harbor, .jungle, .interior])
    func ambienceLoopsQuietlyAndSeamlessly(_ kind: AmbienceKind) {
        let s = SoundSynth.ambience(kind)
        #expect(s.count == Int(16 * SoundSynth.sampleRate))
        let rms = sqrt(s.reduce(0) { $0 + $1 * $1 } / Float(s.count))
        #expect(rms > 0.01, "not silent")
        #expect((s.map(abs).max() ?? 0) <= 0.4, "never loud")
        // The end flows into the start without a click.
        #expect(abs(s[s.count - 1] - s[0]) < 0.12)
    }

    @Test func everyMapHasAnAmbience() {
        #expect(MapID.harbor17.ambience == .harbor)
        #expect(MapID.blocktownOffice.ambience.outdoor == false)
    }
}

struct GraphicsPresetTests {
    @Test func presetsGoFromLightToFull() {
        let presets = GraphicsPreset.allCases
        #expect(zip(presets, presets.dropFirst()).allSatisfy { $0.viewDistance < $1.viewDistance })
        #expect(!GraphicsPreset.low.shadows && GraphicsPreset.ultra.shadows)
        #expect(GraphicsPreset.ultra.particles == .high)
    }
}

struct CosmeticsTests {
    @Test func picturesAreEightByEight() {
        for avatar in PlayerAvatar.allCases {
            #expect(avatar.rows.count == 8 && avatar.rows.allSatisfy { $0.count == 8 }, "\(avatar)")
        }
    }

    @Test func rareItemsNeedCampaignStars() {
        #expect(KnifeFinish.sentinel.isOpen(level: 100, stars: 29) == false)
        #expect(KnifeFinish.sentinel.isOpen(level: 1, stars: 30))
        #expect(PlayerCard.broken.isOpen(level: 1, stars: 10))
        #expect(PlayerAvatar.crown.isOpen(level: 59, stars: 30) == false)
        #expect(WeaponSkin.desert.starsNeeded == 0)
    }

    @Test func knifeFinishPaintsOnlyTheKnife() {
        let blade = KnifeFinish.ocean.color(base: Vec3(0.7, 0.7, 0.7), part: .blade, block: 0)
        #expect(blade == KnifeFinish.ocean.colors?.blade[0])
        let glove = Vec3(0.1, 0.1, 0.1)
        #expect(KnifeFinish.ocean.color(base: glove, part: .glove, block: 0) == glove)
        #expect(KnifeFinish.factory.color(base: glove, part: .blade, block: 3) == glove)
    }

    @Test func oldSavesKeepTheirCosmetics() throws {
        let old = #"{"xp": 1200, "skin": "desert"}"#.data(using: .utf8)!
        let data = try JSONDecoder().decode(ProgressData.self, from: old)
        #expect(data.skin == .desert && data.knife == .factory && data.avatar == .recruit && data.card == .plain)
    }
}

@MainActor
struct BackupTests {
    @Test func backupRoundTrips() throws {
        var progress = ProgressData()
        progress.xp = 4321
        progress.knife = .ocean
        progress.campaignStars = ["firstContact": 3]
        var stats = PlayerStats()
        stats.shots = 99
        let backup = Backup(progress: progress, stats: stats)
        let back = try Backup.decode(Backup.encode(backup))
        #expect(back.progress == progress && back.stats == stats)
    }

    @Test func newerBackupsAreRefused() throws {
        var backup = Backup(progress: ProgressData(), stats: PlayerStats())
        backup.version = Backup.currentVersion + 1
        let data = try Backup.encode(backup)
        #expect(throws: (any Error).self) { try Backup.decode(data) }
    }
}

@MainActor
struct AimAssistTests {
    @Test func findsAVisibleEnemyNearTheCrosshair() throws {
        let session = GameSession(config: GameConfig(mode: .teamDeathmatch, map: .pixelArena, team: .defenders, botsPerTeam: 1, difficulty: .easy),
                                  world: MapLibrary.make(.pixelArena))
        session.worldDidLoad()
        let enemy = try #require(session.bots.firstIndex { $0.team != session.playerTeam })
        session.body.position = Vec3(24.5, 3, 36.5)
        session.bots[enemy].body.position = Vec3(24.5, 3, 26.5)
        session.yaw = 0.03
        session.pitch = -0.02
        let hit = try #require(session.aimAssistCandidate())
        #expect(hit.angle < 0.1)
        session.yaw = 1.2
        #expect(session.aimAssistCandidate() == nil, "far off the crosshair")
        session.shutdown()
    }
}

@Suite struct MusicTests {
    /// Every loop is audible, never clips and is long enough not to grate.
    @Test(arguments: MusicTrack.allCases)
    func loopsAreCleanAndAudible(_ track: MusicTrack) {
        let samples = track.render()
        #expect(Double(samples.count) / SoundSynth.sampleRate > 15)
        #expect(!samples.contains { !$0.isFinite })
        let peak = samples.map(abs).max() ?? 0
        let rms = sqrt(samples.reduce(0) { $0 + $1 * $1 } / Float(samples.count))
        #expect(peak <= 0.81)
        #expect(rms > 0.03)
    }
}

@MainActor @Suite(.serialized) struct CustomMapCloudTests {
    @Test func mapsTravelBetweenDevicesAndDeletionsFollow() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("cloudmaps-\(UUID().uuidString)")
        let maps = CustomMapStore.shared
        maps.folderOverride = folder
        maps.reload()
        defer { maps.folderOverride = nil; maps.reload(); try? FileManager.default.removeItem(at: folder) }
        let cloud = MemoryKeyValueStore()
        let sync = CloudSync(store: cloud)
        // A map made on another device arrives.
        var remote = CustomMap.blank(name: "From the iPad")
        sync.writeMap(remote)
        sync.mergeMaps(into: maps)
        #expect(maps.map(remote.id)?.name == "From the iPad")
        // A newer edit there replaces ours; an older one does not.
        remote.name = "Renamed"
        remote.edited = Date().addingTimeInterval(60)
        sync.writeMap(remote)
        sync.mergeMaps(into: maps)
        #expect(maps.map(remote.id)?.name == "Renamed")
        // A map made here goes up.
        let local = CustomMap.blank(name: "From the Mac")
        maps.saveLocal(local)
        sync.mergeMaps(into: maps)
        #expect(cloud.data(forKey: "map.\(local.id.uuidString)") != nil)
        // Deleted on the other device: it goes here too and does not come back.
        sync.forgetMap(remote.id)
        sync.mergeMaps(into: maps)
        #expect(maps.map(remote.id) == nil)
        #expect(cloud.data(forKey: "map.\(remote.id.uuidString)") == nil)
    }
}

@MainActor
struct AccuracyTests {
    private func spread(_ weapon: WeaponID, speed: Float = 0, in session: GameSession) -> Float {
        session.slots[1] = InventoryItem(weapon)
        session.currentSlot = 1
        session.recoilShots = 0
        session.zoomLevel = 0
        session.body.onGround = true
        session.body.crouched = false
        session.body.velocity = Vec3(speed, 0, 0)
        return session.currentInaccuracy()
    }

    @Test func weaponsKeepTheirOwnCharacter() {
        let session = GameSession(config: GameConfig(mode: .freeTraining, map: .pixelArena), world: MapLibrary.make(.pixelArena))
        // Standing still, the first shot of a rifle is tighter than an SMG's, and an SMG's tighter than the machine gun's.
        #expect(spread(.ak47, in: session) < spread(.p90, in: session))
        #expect(spread(.p90, in: session) < spread(.m249, in: session))
        // Shotgun pellets spread the same whether you stand still or not.
        #expect(spread(.m3, in: session) == WeaponID.m3.spec.spreadBase)
        // The heavy pistol is the most precise standing still and the worst on the move.
        #expect(spread(.deagle, in: session) < spread(.glock, in: session))
        #expect(spread(.deagle, speed: 6, in: session) > spread(.glock, speed: 6, in: session))
        // Running ruins a rifle much more than an SMG.
        #expect(spread(.ak47, speed: 5.5, in: session) > spread(.p90, speed: 5.5, in: session) * 2)
        // A scoped rifle fired without the scope is a guess, the heavier one more so.
        #expect(spread(.awp, in: session) > spread(.scout, in: session))
        #expect(spread(.scout, in: session) >= 0.07)
        session.shutdown()
    }

    @Test func bulletsFollowTheCameraKick() {
        let session = GameSession(config: GameConfig(mode: .freeTraining, map: .pixelArena), world: MapLibrary.make(.pixelArena))
        session.worldDidLoad()
        session.slots[1] = InventoryItem(.ak47)
        session.currentSlot = 1
        session.recoilShots = 8
        // After a few frames the camera shows the whole kick of the spray, not half of it.
        for _ in 0..<30 { _ = session.frame(dt: 1 / 60, aspect: 1.6) }
        let kick = WeaponID.ak47.spec.recoil(after: session.recoilShots)
        #expect(abs(session.punch.y - kick.y) < 0.01)
        session.shutdown()
    }
}
