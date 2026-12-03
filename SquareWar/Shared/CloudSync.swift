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
}

extension NSUbiquitousKeyValueStore: KeyValueStore {}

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
        write(Progression.shared.data, key: "progress", progress: Self.progress(of: Progression.shared.data))
        write(StatsStore.shared.stats, key: "stats", progress: Self.progress(of: StatsStore.shared.stats))
    }

    func pull() {
        guard enabled else { return }
        if let remote: ProgressData = newer(key: "progress", than: Self.progress(of: Progression.shared.data)) {
            Progression.shared.adopt(remote)
        }
        if let remote: PlayerStats = newer(key: "stats", than: Self.progress(of: StatsStore.shared.stats)) {
            StatsStore.shared.adopt(remote)
        }
    }

    /// Forgets the copies in iCloud too, so deleted data does not come back from another device.
    func erase() {
        store.removeObject(forKey: "progress")
        store.removeObject(forKey: "stats")
        store.synchronize()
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
}
