//
//  Backup.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI
import UniformTypeIdentifiers

/// Progress and statistics in one file the player can keep, move to another device or restore.
struct Backup: Codable, Equatable {
    static let currentVersion = 1
    var version = Backup.currentVersion
    var exportedAt = Date()
    var progress: ProgressData
    var stats: PlayerStats

    static func encode(_ backup: Backup) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(backup)
    }

    static func decode(_ data: Data) throws -> Backup {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let backup = try decoder.decode(Backup.self, from: data)
        guard backup.version <= currentVersion else { throw CocoaError(.fileReadCorruptFile) }
        return backup
    }

    @MainActor static var current: Backup {
        Backup(progress: Progression.shared.data, stats: StatsStore.shared.stats)
    }

    /// Replaces this device's progress and statistics with the backup's, and shares them with iCloud.
    @MainActor func restore() {
        Progression.shared.adopt(progress)
        StatsStore.shared.adopt(stats)
        CloudSync.shared.push()
    }
}

/// The backup file for the save panel; the bytes are made and read on the main actor.
nonisolated struct BackupDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.json]
    var data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else { throw CocoaError(.fileReadCorruptFile) }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
