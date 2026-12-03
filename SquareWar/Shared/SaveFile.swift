//
//  SaveFile.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation

/// Saved games on disk: JSON files in Application Support, each wrapped with a format version
/// and kept with a backup of the previous save.
///
/// Loading tries the save, then the backup. A file that cannot be read is set aside as
/// `<name>.corrupt.json` instead of being overwritten, so nothing is lost silently.
/// Files written before versioning (the bare data) still load and are rewritten on the next save.
nonisolated enum SaveFile {
    /// Bump when a saved type changes in a way the lenient decoders cannot absorb, and migrate in `load`.
    static let currentVersion = 1

    private struct Envelope<T: Codable>: Codable {
        var version: Int
        var savedAt: Date
        var data: T
    }

    /// Where saves live. Tests pass their own temporary folder to each call.
    static let folder: URL? = {
        guard let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        return dir.appendingPathComponent("SquareWar", isDirectory: true)
    }()

    static func url(_ name: String, suffix: String = "", in folder: URL? = folder) -> URL? {
        guard let folder else { return nil }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("\(name)\(suffix).json")
    }

    /// The saved value, from the save or its backup, or nil when there is none that can be read.
    static func load<T: Codable>(_ type: T.Type, name: String, in folder: URL? = folder) -> T? {
        guard let main = url(name, in: folder) else { return nil }
        if let value: T = read(main) { return value }
        if FileManager.default.fileExists(atPath: main.path), let corrupt = url(name, suffix: ".corrupt", in: folder) {
            try? FileManager.default.removeItem(at: corrupt)
            try? FileManager.default.moveItem(at: main, to: corrupt)
        }
        guard let backup = url(name, suffix: ".backup", in: folder), let value: T = read(backup) else { return nil }
        return value
    }

    /// Writes the value atomically, keeping the previous save as the backup.
    @discardableResult
    static func save<T: Codable>(_ value: T, name: String, in folder: URL? = folder) -> Bool {
        // Test matches must not change the saves of whoever runs them.
        if folder == Self.folder && isRunningTests { return false }
        guard let main = url(name, in: folder), let backup = url(name, suffix: ".backup", in: folder) else { return false }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(Envelope(version: currentVersion, savedAt: Date(), data: value)) else { return false }
        let fm = FileManager.default
        if fm.fileExists(atPath: main.path), (read(main) as T?) != nil {
            try? fm.removeItem(at: backup)
            try? fm.copyItem(at: main, to: backup)
        }
        do {
            try data.write(to: main, options: .atomic)
            return true
        } catch {
            return false
        }
    }

    /// Removes a save with its backup and any set-aside copy.
    static func delete(name: String, in folder: URL? = folder) {
        for suffix in ["", ".backup", ".corrupt"] {
            if let u = url(name, suffix: suffix, in: folder) { try? FileManager.default.removeItem(at: u) }
        }
    }

    private static var isRunningTests: Bool { ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil }

    private static func read<T: Codable>(_ url: URL) -> T? {
        guard let data = try? Data(contentsOf: url), !data.isEmpty else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let envelope = try? decoder.decode(Envelope<T>.self, from: data) { return envelope.data }
        // Before versioning the file held the bare value, with dates in the default format.
        return try? JSONDecoder().decode(T.self, from: data)
    }
}
