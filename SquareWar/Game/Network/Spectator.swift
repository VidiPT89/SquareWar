//
//  Spectator.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation

/// Watching a network match that was already running: the camera rides behind one soldier,
/// fire moves to the next living one and the aim key goes back to the previous.
extension GameSession {
    func updateSpectatorCamera() {
        let alive = bots.indices.filter { bots[$0].alive }
        guard !alive.isEmpty else { spectating = nil; return }
        let current = spectating.flatMap { alive.firstIndex(of: $0) }
        if pendingPressed.contains(.fire) {
            spectating = alive[((current ?? -1) + 1) % alive.count]
        } else if pendingPressed.contains(.aim) {
            spectating = alive[((current ?? 0) - 1 + alive.count) % alive.count]
        } else if current == nil {
            spectating = alive.first
        }
    }
}
