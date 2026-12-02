//
//  MapStore.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation

/// Builds maps off the main thread. The menu keeps its own copy; every match gets a fresh one.
final class MapStore {
    static let shared = MapStore()

    private var showcaseWorld: World?
    private var showcaseTask: Task<World, Never>?

    private init() {}

    func showcase() async -> World {
        if let showcaseWorld { return showcaseWorld }
        if let showcaseTask { return await showcaseTask.value }
        let task = Task.detached(priority: .userInitiated) { MapLibrary.make(.sandstoneCitadel) }
        showcaseTask = task
        let world = await task.value
        showcaseWorld = world
        return world
    }

    func fresh(_ id: MapID) async -> World {
        await Task.detached(priority: .userInitiated) { MapLibrary.make(id) }.value
    }
}
