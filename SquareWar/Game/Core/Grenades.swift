//
//  Grenades.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import simd

extension GameSession {
    func handleGrenade(pressed: Set<GameAction>) {
        let kind = currentGrenade
        guard (grenades[kind] ?? 0) > 0 else { return }
        if !pinPulled && throwTimer <= 0 && drawTimer <= 0 && (pressed.contains(.fire) || pressed.contains(.aim)) {
            pinPulled = true
            underhand = pressed.contains(.aim) && !pressed.contains(.fire)
            audio.play(.pinPull, volume: 0.7)
        }
        if pinPulled && !heldActions.contains(.fire) && !heldActions.contains(.aim) {
            throwGrenade(kind)
        }
    }

    private func launchVelocity(underhand: Bool) -> (Vec3, Vec3) {
        let forward = MathX.forward(yaw: yaw, pitch: pitch)
        let right = MathX.right(yaw: yaw)
        let origin = body.eyePosition + forward * 0.4 + right * 0.12 - Vec3(0, 0.08, 0)
        let speed: Float = underhand ? 7 : 15.5
        let velocity = forward * speed + Vec3(0, underhand ? 1.5 : 2.2, 0) + Vec3(body.velocity.x, max(0, body.velocity.y), body.velocity.z) * 0.7
        return (origin, velocity)
    }

    private func throwGrenade(_ kind: WeaponID) {
        pinPulled = false
        throwTimer = 0.4
        let (origin, velocity) = launchVelocity(underhand: underhand)
        let fuse: Float = kind == .smokeGrenade ? 3 : 1.6
        projectiles.append(GrenadeProjectile(kind: kind, position: origin, velocity: velocity, fuse: fuse,
                                             spin: Vec3(rng.range(-8, 8), rng.range(-8, 8), 0)))
        grenades[kind, default: 1] -= 1
        audio.play(.knifeSwing, volume: 0.4)
        stats.update { $0.grenadesThrown += 1 }
        emit(.grenadeThrown(kind))
        if (grenades[kind] ?? 0) <= 0 {
            grenades[kind] = nil
            if let next = [WeaponID.heGrenade, .flashbang, .smokeGrenade].first(where: { (grenades[$0] ?? 0) > 0 }) {
                currentGrenade = next
                drawTimer = 0.5
            } else {
                let fallback = slots[lastSlot] != nil ? lastSlot : ([1, 2, 3].first { slots[$0] != nil } ?? 3)
                currentSlot = fallback
                weaponChanged()
            }
        } else {
            drawTimer = 0.5
        }
    }

    /// Points along the path the grenade would follow if thrown now (free training aid).
    func trajectoryPreview() -> [Vec3] {
        let (origin, velocity) = launchVelocity(underhand: heldActions.contains(.aim) && !heldActions.contains(.fire))
        var g = GrenadeProjectile(kind: currentGrenade, position: origin, velocity: velocity, fuse: 3)
        var points: [Vec3] = []
        let dt: Float = 1 / 40
        for i in 0..<100 {
            _ = g.step(dt: dt, world: world)
            if i % 2 == 0 { points.append(g.position) }
            if g.restTime > 0.2 { break }
        }
        return points
    }

    func updateProjectiles(_ dt: Float) {
        var i = 0
        while i < projectiles.count {
            var p = projectiles[i]
            let bounce = p.step(dt: dt, world: world)
            if bounce > 2 { audio.play(.grenadeBounce, at: p.position, volume: min(1, bounce / 10)) }
            var detonate = false
            switch p.kind {
            case .smokeGrenade: detonate = (p.age > 1.2 && p.restTime > 0.3) || p.age > p.fuse
            default: detonate = p.age >= p.fuse
            }
            if detonate {
                projectiles.remove(at: i)
                detonateGrenade(p)
                continue
            }
            projectiles[i] = p
            i += 1
        }
    }

    private func detonateGrenade(_ g: GrenadeProjectile) {
        switch g.kind {
        case .heGrenade: explode(at: g.position, owner: g.owner)
        case .flashbang: flashbang(at: g.position, owner: g.owner)
        default: smoke(at: g.position)
        }
    }

    private func explode(at p: Vec3, owner: Combatant) {
        netEvent(.explosion(x: p.x, y: p.y, z: p.z))
        audio.play(.explosion, at: p, volume: 1)
        effects.explosion(at: p)
        let eye = body.eyePosition
        let distance = simd_distance(p, eye)
        shake = max(shake, max(0, 1.2 - distance / 18))
        let radius: Float = 7.5
        let damageSource = p + Vec3(0, 0.3, 0)
        if !dead, distance < radius, world.lineOfSight(from: damageSource, to: body.position + Vec3(0, 1, 0)) {
            var damage = 98 * pow(1 - distance / radius, 1.3)
            if armor > 0 {
                let absorbed = damage * 0.5
                armor = max(0, armor - absorbed * 0.5)
                damage -= absorbed
            }
            if owner == .player || team(of: owner) != playerTeam || !hasMatch {
                damagePlayer(damage, from: p, attacker: owner == .player ? nil : owner, weapon: .heGrenade)
            }
        }
        let spec = WeaponID.heGrenade.spec
        let ownerTeam = team(of: owner)
        for (i, b) in bots.enumerated() where b.alive && (b.team != ownerTeam || owner == .bot(i)) {
            let center = b.body.position + Vec3(0, 1, 0)
            let dist = simd_distance(center, p)
            guard dist < radius, world.lineOfSight(from: damageSource, to: center) else { continue }
            let damage = 98 * pow(1 - dist / radius, 1.3)
            damageBot(i, zone: .chest, amount: damage, weapon: .heGrenade, attacker: owner == .bot(i) ? nil : owner,
                      direction: simd_normalize(center - p), point: center, wallbang: false, explosive: true)
            if owner == .player { emit(.grenadeHit(.heGrenade)) }
        }
        noise(at: p, radius: 40, from: owner)
        for (i, d) in dummies.enumerated() where d.alive {
            let center = d.position + Vec3(0, 1, 0)
            let dist = simd_distance(center, p)
            guard dist < radius, world.lineOfSight(from: damageSource, to: center) else { continue }
            let damage = 98 * pow(1 - dist / radius, 1.3)
            damageDummy(i, zone: .chest, amount: damage, spec: spec, direction: simd_normalize(center - p), point: center, wallbang: false, explosive: true)
        }
        let r = 3
        let c = BlockPos(Int(floor(p.x)), Int(floor(p.y)), Int(floor(p.z)))
        for y in (c.y - r)...(c.y + r) {
            for z in (c.z - r)...(c.z + r) {
                for x in (c.x - r)...(c.x + r) {
                    let info = world.block(x, y, z).info
                    guard info.hitPoints > 0 else { continue }
                    let pos = BlockPos(x, y, z)
                    let dist = simd_distance(pos.center, p)
                    guard dist < Float(r) + 0.5 else { continue }
                    if world.damageBlock(x, y, z, amount: Int(200 * (1 - dist / 4))) { breakBlock(pos, info: info) }
                }
            }
        }
    }

    private func flashbang(at p: Vec3, owner: Combatant) {
        audio.play(.flashPop, at: p, volume: 1)
        effects.flash(at: p)
        let ownerTeam = team(of: owner)
        for i in bots.indices where bots[i].alive {
            let eye = bots[i].eye
            let distance = simd_distance(p, eye)
            guard distance < 30, world.lineOfSight(from: p, to: eye), !smokes.contains(where: { $0.blocks(from: p, to: eye) }) else { continue }
            let facing = simd_dot(bots[i].forward, simd_normalize(p - eye))
            // Teammates of the thrower hear the call and look away.
            let warned: Float = bots[i].team == ownerTeam && owner != .bot(i) ? 0.35 : 1
            let strength = (facing > 0.4 ? 1 : 0.3) * MathX.clamp(1.25 - distance / 24, 0, 1) * warned
            guard strength > 0.1 else { continue }
            bots[i].flashBlind = max(bots[i].flashBlind, strength * 3.5)
            if owner == .player && bots[i].team != ownerTeam && strength > 0.5 { emit(.enemyFlashed) }
        }
        guard !dead else { return }
        let eye = body.eyePosition
        let distance = simd_distance(p, eye)
        guard distance < 32, world.lineOfSight(from: p, to: eye) else { return }
        if smokes.contains(where: { $0.blocks(from: p, to: eye) }) { return }
        let facing = simd_dot(MathX.forward(yaw: yaw, pitch: pitch), simd_normalize(p - eye))
        let angleFactor: Float = facing > 0.5 ? 1 : (facing > -0.1 ? 0.55 : 0.22)
        let strength = angleFactor * MathX.clamp(1.25 - distance / 26, 0, 1)
        guard strength > 0.05 else { return }
        flashBlind = max(flashBlind, strength * 4.5)
        if strength > 0.35 { audio.play(.earRing, volume: min(1, strength) * Float(settings.reduceFlashes ? 0.5 : 1)) }
    }

    private func smoke(at p: Vec3) {
        audio.play(.smokeHiss, at: p, volume: 0.9)
        smokes.append(SmokeCloud.make(at: p, world: world))
    }
}
