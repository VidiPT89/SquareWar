//
//  AimLab.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import simd

/// Aim training: cubes appear in front of the firing line for 60 seconds; hit them fast and accurately.
extension GameSession {
    func updateAimLab(_ dt: Float) {
        switch aimPhase {
        case .countdown:
            let before = Int(ceil(aimCountdown))
            aimCountdown -= dt
            let after = Int(ceil(aimCountdown))
            if after != before && after > 0 { audio.play(.countdown) }
            if aimCountdown <= 0 {
                aimPhase = .running
                audio.play(.killConfirm)
            }
        case .running:
            aimTimeLeft -= dt
            for i in targets.indices {
                targets[i].age += dt
                targets[i].position += targets[i].velocity * dt
                if let wall = world.targetWall {
                    let lo = Vec3(Float(wall.min.x), Float(wall.min.y), Float(wall.min.z)) + Vec3(repeating: 0.5)
                    let hi = Vec3(Float(wall.max.x), Float(wall.max.y), Float(wall.max.z)) - Vec3(repeating: 0.5)
                    for axis in 0..<3 where targets[i].position[axis] < lo[axis] || targets[i].position[axis] > hi[axis] {
                        targets[i].velocity[axis] = -targets[i].velocity[axis]
                    }
                }
            }
            targets.removeAll { !$0.alive }
            while targets.count < 3 { spawnTarget() }
            if aimTimeLeft <= 0 { finishAimLab() }
        case .finished:
            break
        }
    }

    private func spawnTarget() {
        guard let wall = world.targetWall else { return }
        let lo = Vec3(Float(wall.min.x), Float(wall.min.y), Float(wall.min.z))
        let hi = Vec3(Float(wall.max.x), Float(wall.max.y), Float(wall.max.z))
        var position = Vec3.zero
        for _ in 0..<8 {
            position = Vec3(rng.range(lo.x, hi.x), rng.range(lo.y, hi.y), rng.range(lo.z, hi.z))
            if !targets.contains(where: { simd_distance($0.position, position) < 3 }) { break }
        }
        let progress = 1 - aimTimeLeft / 60
        let size = rng.range(0.55, 1.1) * (1 - progress * 0.35)
        let moving = rng.unit() < 0.25 + progress * 0.4
        let velocity = moving ? Vec3(rng.range(-3, 3), rng.range(-1.5, 1.5), 0) : .zero
        targets.append(AimTarget(position: position, size: size, startSize: size, velocity: velocity,
                                 lifetime: max(1.4, 2.8 - progress * 1.2), spawnTime: clock))
        audio.play(.targetSpawn, at: position, volume: 0.5)
    }

    func hitTarget(_ index: Int, at point: Vec3) {
        guard targets.indices.contains(index), targets[index].alive else { return }
        let t = targets[index]
        let reaction = clock - t.spawnTime
        let sizeBonus = 1.6 - Double(t.currentSize)
        let speedBonus = max(0.2, 1.6 - reaction)
        let points = Int((60 * speedBonus + 40 * sizeBonus).rounded()) + (t.velocity == .zero ? 0 : 25)
        aimScore += max(10, points)
        aimReactionTotal += reaction
        targets.remove(at: index)
        effects.blockBreak(BlockPos(Int(floor(t.position.x)), Int(floor(t.position.y)), Int(floor(t.position.z))), color: Vec3(0.95, 0.3, 0.25), glass: false)
        effects.flash(at: t.position)
        hitMarkerTimer = 1
        headshotMarker = false
        audio.play(.targetHit, volume: 0.8)
    }

    private func finishAimLab() {
        guard !finishedSaved else { return }
        finishedSaved = true
        aimPhase = .finished
        targets.removeAll()
        audio.play(.sessionEnd)
        let reaction = aimHits > 0 ? aimReactionTotal / Double(aimHits) : 0
        let accuracy = aimShots > 0 ? Double(aimHits) / Double(aimShots) : 0
        let best = aimScore > stats.stats.aimBestScore
        stats.update {
            $0.aimSessions += 1
            $0.aimBestScore = max($0.aimBestScore, aimScore)
            $0.aimBestAccuracy = max($0.aimBestAccuracy, accuracy)
            if aimHits > 0 {
                $0.aimReactionTotal += aimReactionTotal
                $0.aimReactionSamples += aimHits
            }
        }
        stats.save()
        if aimScore >= 3000 { Progression.shared.unlock(.aimAce) }
        Progression.shared.addXP(aimScore / 40)
        hud.set(\.aimResult, AimLabResult(score: aimScore, hits: aimHits, shots: aimShots, reaction: reaction, best: best))
        releasePointer()
    }
}
