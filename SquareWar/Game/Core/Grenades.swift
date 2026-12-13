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
        let fuse = GrenadeProjectile.fuse(for: kind)
        projectiles.append(GrenadeProjectile(kind: kind, position: origin, velocity: velocity, fuse: fuse,
                                             spin: Vec3(rng.range(-8, 8), rng.range(-8, 8), 0)))
        grenades[kind, default: 1] -= 1
        audio.play(.knifeSwing, volume: 0.4)
        stats.update { $0.grenadesThrown += 1 }
        emit(.grenadeThrown(kind))
        if (grenades[kind] ?? 0) <= 0 {
            grenades[kind] = nil
            if let next = WeaponID.grenadeOrder.first(where: { (grenades[$0] ?? 0) > 0 }) {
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
            case .decoy: detonate = p.restTime > 0.3 || p.age > p.fuse
            // Bursts when it lands on the floor, or in the air once the fuse runs out.
            case .incendiary: detonate = (p.restTime > 0.05 && p.age > 0.2) || p.age > p.fuse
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
        case .incendiary: ignite(at: g.position, owner: g.owner)
        case .decoy: decoys.append(DecoyBeacon(position: g.position, owner: g.owner, weapon: decoyWeapon(for: g.owner)))
        default: smoke(at: g.position)
        }
    }

    // MARK: Incendiary

    private func ignite(at p: Vec3, owner: Combatant) {
        audio.play(.fireIgnite, at: p, volume: 1)
        netEvent(.sound(id: SoundID.fireIgnite.rawValue, x: p.x, y: p.y, z: p.z, volume: 1))
        // Thrown into smoke, it goes out at once.
        if smokes.contains(where: { s in s.opacity > 0.3 && s.cells.contains { simd_distance($0, p) < 1.5 } }) {
            effects.extinguish(at: p)
            return
        }
        let fire = FireZone.make(at: p, world: world, owner: owner)
        guard !fire.cells.isEmpty else { effects.extinguish(at: p); return }
        fires.append(fire)
        noise(at: p, radius: 25, from: owner, kind: .blast)
    }

    /// Burns whoever stands in the fire, crackles, throws sparks and lets smoke put it out.
    func updateFires(_ dt: Float) {
        guard !fires.isEmpty else { return }
        for k in fires.indices {
            fires[k].age += dt
            let fire = fires[k]
            if smokes.contains(where: { s in s.opacity > 0.3 && s.cells.contains { simd_distance($0, fire.center) < 3 } }) {
                fires[k].age = FireZone.lifetime
                effects.extinguish(at: fire.center)
                continue
            }
            if !isNetClient {
                fires[k].bite -= dt
                if fires[k].bite <= 0 {
                    fires[k].bite = FireZone.biteInterval
                    burn(fire)
                }
            }
            if rng.unit() < dt * 3 { audio.play(.fireCrackle, at: fire.center, volume: 0.55 * fire.intensity) }
            for _ in 0..<2 where rng.unit() < dt * 30 * fire.intensity {
                let c = fire.cells[Int(rng.range(0, Float(fire.cells.count) - 0.001))]
                effects.flame(at: c + Vec3(rng.range(-0.4, 0.4), 0.1, rng.range(-0.4, 0.4)))
            }
        }
        fires.removeAll { !$0.alive }
    }

    private func burn(_ fire: FireZone) {
        let amount = FireZone.damagePerSecond * FireZone.biteInterval * fire.intensity
        guard amount > 0.5 else { return }
        let owner = fire.owner
        if !dead, fire.burns(body.position), owner == .player || canHurt(owner, .player) || !hasMatch {
            damagePlayer(amount * hurtScale(owner, .player), from: fire.center, attacker: owner == .player ? nil : owner, weapon: .incendiary)
        }
        for (i, b) in bots.enumerated() where b.alive && (canHurt(owner, .bot(i)) || owner == .bot(i)) && fire.burns(b.body.position) {
            let center = b.body.position + Vec3(0, 0.4, 0)
            damageBot(i, zone: .legs, amount: amount * hurtScale(owner, .bot(i)), weapon: .incendiary, attacker: owner == .bot(i) ? nil : owner,
                      direction: Vec3(0, 1, 0), point: center, wallbang: false, explosive: true)
        }
        for (i, d) in dummies.enumerated() where d.alive && fire.burns(d.position) {
            damageDummy(i, zone: .legs, amount: amount, spec: WeaponID.incendiary.spec, direction: Vec3(0, 1, 0),
                        point: d.position + Vec3(0, 0.4, 0), wallbang: false, explosive: true)
        }
    }

    /// The closest fire a bot or the player stands in, if any.
    func fire(at feet: Vec3) -> FireZone? { fires.first { $0.burns(feet) } }

    // MARK: Decoy

    /// The gun a decoy imitates: the thrower's primary, else the pistol.
    private func decoyWeapon(for owner: Combatant) -> WeaponID {
        switch owner {
        case .player: return slots[1]?.weapon ?? slots[2]?.weapon ?? .usp
        case .bot(let i): return bots.indices.contains(i) ? (bots[i].primary?.weapon ?? bots[i].pistol?.weapon ?? .glock) : .glock
        }
    }

    func updateDecoys(_ dt: Float) {
        guard !decoys.isEmpty else { return }
        for k in decoys.indices {
            decoys[k].age += dt
            if decoys[k].shotsLeft > 0 {
                decoys[k].shotTimer -= dt
                if decoys[k].shotTimer <= 0 {
                    let d = decoys[k]
                    let spec = d.weapon.spec
                    decoys[k].shotsLeft -= 1
                    decoys[k].shotTimer = max(0.09, spec.fireInterval) * rng.range(1, 1.4)
                    decoys[k].lastShot = d.age
                    let distance = simd_distance(d.position, body.eyePosition)
                    if distance < 90 { audio.play(spec.sound, at: d.position, volume: max(0.15, 1 - distance / 90) * 0.85) }
                    netEvent(.sound(id: spec.sound.rawValue, x: d.position.x, y: d.position.y, z: d.position.z, volume: 0.85))
                    noise(at: d.position, radius: 45, from: d.owner)
                }
            } else {
                decoys[k].nextBurst -= dt
                if decoys[k].nextBurst <= 0 {
                    decoys[k].shotsLeft = Int(rng.range(1, 5.99))
                    decoys[k].nextBurst = rng.range(1.2, 3.2)
                }
            }
            if !decoys[k].alive {
                audio.play(.grenadeBounce, at: decoys[k].position, volume: 0.8)
                effects.flash(at: decoys[k].position)
            }
        }
        decoys.removeAll { !$0.alive }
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
            if owner == .player || canHurt(owner, .player) || !hasMatch {
                // Armour only wears down from a blast that can hurt: a teammate's grenade without friendly fire leaves it whole.
                var damage = 98 * pow(1 - distance / radius, 1.3)
                if armor > 0 {
                    let absorbed = damage * 0.5
                    armor = max(0, armor - absorbed * 0.5)
                    damage -= absorbed
                }
                damagePlayer(damage * hurtScale(owner, .player), from: p, attacker: owner == .player ? nil : owner, weapon: .heGrenade)
            }
        }
        let spec = WeaponID.heGrenade.spec
        for (i, b) in bots.enumerated() where b.alive && (canHurt(owner, .bot(i)) || owner == .bot(i)) {
            let center = b.body.position + Vec3(0, 1, 0)
            let dist = simd_distance(center, p)
            guard dist < radius, world.lineOfSight(from: damageSource, to: center) else { continue }
            let damage = 98 * pow(1 - dist / radius, 1.3)
            damageBot(i, zone: .chest, amount: damage * hurtScale(owner, .bot(i)), weapon: .heGrenade, attacker: owner == .bot(i) ? nil : owner,
                      direction: simd_normalize(center - p), point: center, wallbang: false, explosive: true)
            if owner == .player { emit(.grenadeHit(.heGrenade)) }
        }
        noise(at: p, radius: 40, from: owner, kind: .blast)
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
        for i in bots.indices where bots[i].alive {
            let eye = bots[i].eye
            let distance = simd_distance(p, eye)
            guard distance < 30, world.lineOfSight(from: p, to: eye), !smokes.contains(where: { $0.blocks(from: p, to: eye) }) else { continue }
            let facing = simd_dot(bots[i].forward, simd_normalize(p - eye))
            // Teammates of the thrower hear the call and look away.
            let warned: Float = !hostile(owner, .bot(i)) && owner != .bot(i) ? 0.35 : 1
            let strength = (facing > 0.4 ? 1 : 0.3) * MathX.clamp(1.25 - distance / 24, 0, 1) * warned
            guard strength > 0.1 else { continue }
            bots[i].flashBlind = max(bots[i].flashBlind, strength * 3.5)
            if owner == .player && hostile(owner, .bot(i)) && strength > 0.5 { emit(.enemyFlashed) }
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
        let cloud = SmokeCloud.make(at: p, world: world)
        smokes.append(cloud)
        for k in fires.indices where cloud.cells.contains(where: { c in simd_distance(c, fires[k].center) < 3 }) {
            fires[k].age = FireZone.lifetime
            effects.extinguish(at: fires[k].center)
        }
    }
}

extension GrenadeProjectile {
    static func fuse(for kind: WeaponID) -> Float {
        switch kind {
        case .smokeGrenade, .decoy: 3
        case .incendiary: 2
        default: 1.6
        }
    }
}
