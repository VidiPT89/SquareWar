//
//  CloudSync.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation

/// Somewhere small to keep data by key: iCloud key-value storage in the app, a dictionary in tests.
protocol KeyValueStore: AnyObject {
    func data(forKey key: String) -> Data?
    func set(_ value: Any?, forKey key: String)
    func removeObject(forKey key: String)
    @discardableResult func synchronize() -> Bool
    var storedKeys: [String] { get }
}

extension NSUbiquitousKeyValueStore: KeyValueStore {
    var storedKeys: [String] { Array(dictionaryRepresentation.keys) }
}

/// Keeps progress and statistics the same on every device signed in to the same iCloud account.
///
/// It uses iCloud key-value storage: a few kilobytes of JSON in the player's own iCloud, no server and
/// no account of the game's own, and the game works the same offline or without iCloud. Each copy carries
/// a measure of how far the player got; a device adopts the copy from iCloud only when it went further,
/// so a fresh install picks up the progress and an older device never overwrites a newer one.
@MainActor
final class CloudSync {
    static let shared = CloudSync(store: NSUbiquitousKeyValueStore.default)

    struct Copy<T: Codable>: Codable {
        var progress: Double
        var savedAt: Date
        var data: T
    }

    private let store: KeyValueStore
    private var observing = false
    /// Off in test runs, so tests never touch the player's iCloud.
    var enabled: Bool { AppSettings.shared.iCloudSync && ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil }

    init(store: KeyValueStore) {
        self.store = store
    }

    static func progress(of p: ProgressData) -> Double {
        Double(p.xp) + Double(p.achievements.count) * 10 + Double(p.missionsDone.values.reduce(0, +))
    }

    static func progress(of s: PlayerStats) -> Double {
        s.totalSeconds + Double(s.matchesPlayed) * 60 + Double(s.aimSessions) * 30
    }

    /// Starts listening to changes from other devices and brings in anything newer.
    func start() {
        guard enabled else { return }
        if !observing {
            observing = true
            NotificationCenter.default.addObserver(forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
                                                   object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { CloudSync.shared.pull() }
            }
        }
        store.synchronize()
        pull()
        push()
    }

    func push() {
        guard enabled else { return }
        // Clear first, or this device would send the erased progress back up for the others to adopt.
        applyRemoteErase()
        write(Progression.shared.data, key: "progress", progress: Self.progress(of: Progression.shared.data))
        write(StatsStore.shared.stats, key: "stats", progress: Self.progress(of: StatsStore.shared.stats))
    }

    func pull() {
        guard enabled else { return }
        applyRemoteErase()
        if let remote: ProgressData = newer(key: "progress", than: Self.progress(of: Progression.shared.data)) {
            Progression.shared.adopt(remote)
        }
        if let remote: PlayerStats = newer(key: "stats", than: Self.progress(of: StatsStore.shared.stats)) {
            StatsStore.shared.adopt(remote)
        }
        mergeMaps(into: CustomMapStore.shared)
    }

    // MARK: Maps made in the editor

    /// Key-value storage holds 1 MB in all: maps share most of it, newest first, and a very large map stays on its device.
    static let mapLimit = 128 * 1024
    static let mapsBudget = 768 * 1024

    func pushMap(_ map: CustomMap) {
        guard enabled else { return }
        writeMap(map)
        store.synchronize()
    }

    func deleteMap(_ id: UUID) {
        guard enabled else { return }
        forgetMap(id)
        store.synchronize()
    }

    func writeMap(_ map: CustomMap) {
        guard let data = try? JSONEncoder().encode(map), data.count <= Self.mapLimit else { return }
        let others = store.storedKeys.filter { $0.hasPrefix("map.") && $0 != "map.\(map.id.uuidString)" }
            .reduce(0) { $0 + (store.data(forKey: $1)?.count ?? 0) }
        guard others + data.count <= Self.mapsBudget else { return }
        store.set(data, forKey: "map.\(map.id.uuidString)")
    }

    func forgetMap(_ id: UUID) {
        store.removeObject(forKey: "map.\(id.uuidString)")
        var deleted = deletedMaps
        deleted.insert(id.uuidString)
        store.set(try? JSONEncoder().encode(Array(deleted).sorted().suffix(200)), forKey: "maps.deleted")
    }

    private var deletedMaps: Set<String> {
        guard let data = store.data(forKey: "maps.deleted"), let list = try? JSONDecoder().decode([String].self, from: data) else { return [] }
        return Set(list)
    }

    /// Brings in maps made or changed on another device, removes the ones deleted there and sends up the ones only here.
    func mergeMaps(into maps: CustomMapStore) {
        let deleted = deletedMaps
        for map in maps.maps where deleted.contains(map.id.uuidString) { maps.removeLocal(map.id) }
        for key in store.storedKeys where key.hasPrefix("map.") {
            guard let data = store.data(forKey: key), let remote = try? JSONDecoder().decode(CustomMap.self, from: data),
                  !deleted.contains(remote.id.uuidString) else { continue }
            if let local = maps.map(remote.id), local.edited >= remote.edited { continue }
            maps.saveLocal(remote)
        }
        let inCloud = Set(store.storedKeys)
        for map in maps.maps where !inCloud.contains("map.\(map.id.uuidString)") { writeMap(map) }
    }

    /// Forgets the copies in iCloud too, and leaves the time of the erase there: another device that still
    /// has the old progress clears it when it sees that, instead of sending it back up.
    func erase(now: Date = Date()) {
        store.removeObject(forKey: "progress")
        store.removeObject(forKey: "stats")
        store.set(try? JSONEncoder().encode(now), forKey: Self.erasedKey)
        // Test runs use a store of their own and must not touch the player's record.
        if enabled { lastErase = now }
        store.synchronize()
    }

    static let erasedKey = "erasedAt"

    /// The newest erase this device has already applied.
    private var lastErase: Date {
        get { Date(timeIntervalSince1970: UserDefaults.standard.double(forKey: "cloud.lastErase")) }
        set { UserDefaults.standard.set(newValue.timeIntervalSince1970, forKey: "cloud.lastErase") }
    }

    /// Clears this device's progress and statistics when another device erased them since the last look.
    private func applyRemoteErase() {
        guard let data = store.data(forKey: Self.erasedKey), let erasedAt = try? JSONDecoder().decode(Date.self, from: data),
              erasedAt > lastErase else { return }
        lastErase = erasedAt
        Progression.shared.adopt(ProgressData())
        StatsStore.shared.adopt(PlayerStats())
    }

    // MARK: Copies

    func write<T: Codable>(_ value: T, key: String, progress: Double) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(Copy(progress: progress, savedAt: Date(), data: value)) else { return }
        // Key-value storage keeps at most 1 MB in all; these saves are a few kilobytes.
        guard data.count < 256 * 1024 else { return }
        store.set(data, forKey: key)
    }

    /// The copy in iCloud, when it went further than the local one.
    func newer<T: Codable>(key: String, than local: Double) -> T? {
        guard let data = store.data(forKey: key) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let copy = try? decoder.decode(Copy<T>.self, from: data), copy.progress > local + 0.5 else { return nil }
        return copy.data
    }
}

/// Dictionary store for tests.
final class MemoryKeyValueStore: KeyValueStore {
    var values: [String: Any] = [:]
    func data(forKey key: String) -> Data? { values[key] as? Data }
    func set(_ value: Any?, forKey key: String) { values[key] = value }
    func removeObject(forKey key: String) { values[key] = nil }
    func synchronize() -> Bool { true }
    var storedKeys: [String] { Array(values.keys) }
}
