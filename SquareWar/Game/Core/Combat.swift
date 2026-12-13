//
//  Combat.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import simd
#if os(iOS)
import UIKit
#endif

extension GameSession {
    // MARK: Inventory

    func handleInventoryActions() {
        let pressed = pendingPressed
        if radioMenu == nil {
            if pressed.contains(.slot1) { select(slot: 1) }
            if pressed.contains(.slot2) { select(slot: 2) }
            if pressed.contains(.slot3) { select(slot: 3) }
            if pressed.contains(.slot4) { cycleGrenade() }
            if pressed.contains(.slot5) { select(slot: 5) }
        }
        if pressed.contains(.lastWeapon) { select(slot: lastSlot) }
        if pressed.contains(.nextWeapon) { cycle(1) }
        if pressed.contains(.previousWeapon) { cycle(-1) }
        if pressed.contains(.drop) { dropCurrent() }
        if pressed.contains(.use) { useNearest() }
        if pressed.contains(.inspect) && reloadTimer <= 0 && drawTimer <= 0 && zoomLevel == 0 { inspectTimer = 2.4 }
        if pressed.contains(.nightVision) && hasNightVision {
            nightVisionOn.toggle()
            audio.play(.zoom, volume: 0.6)
        }
        if pressed.contains(.reload) { startReload() }
    }

    private var availableSlots: [Int] {
        var list = [1, 2, 3].filter { slots[$0] != nil }
        if grenades.values.contains(where: { $0 > 0 }) { list.append(4) }
        if hasBomb { list.append(5) }
        return list.sorted()
    }

    func select(slot: Int) {
        guard slot != currentSlot || slot == 4 else { return }
        if slot == 5 && !hasBomb { return }
        if slot == 4 {
            guard grenades.values.contains(where: { $0 > 0 }) else { return }
            if (grenades[currentGrenade] ?? 0) == 0, let first = WeaponID.grenadeOrder.first(where: { (grenades[$0] ?? 0) > 0 }) {
                currentGrenade = first
            }
        } else if slots[slot] == nil {
            return
        }
        if currentSlot != slot { lastSlot = currentSlot }
        currentSlot = slot
        weaponChanged()
    }

    private func cycleGrenade() {
        let owned = WeaponID.grenadeOrder.filter { (grenades[$0] ?? 0) > 0 }
        guard !owned.isEmpty else { return }
        if currentSlot == 4, let index = owned.firstIndex(of: currentGrenade) {
            currentGrenade = owned[(index + 1) % owned.count]
            weaponChanged()
        } else {
            currentGrenade = owned[0]
            select(slot: 4)
        }
    }

    private func cycle(_ direction: Int) {
        let list = availableSlots
        guard let index = list.firstIndex(of: currentSlot) else { return }
        let next = list[(index + direction + list.count) % list.count]
        select(slot: next)
    }

    func weaponChanged() {
        drawTimer = activeSpec.drawTime
        reloadTimer = 0
        zoomLevel = 0
        inspectTimer = 0
        pinPulled = false
        recoilShots = 0
        audio.play(.draw, volume: 0.6)
    }

    // MARK: Reload

    func startReload() {
        guard currentSlot != 4, var item = slots[currentSlot] else { return }
        let spec = item.weapon.spec
        guard spec.magazine > 0, item.clip < spec.magazine, reloadTimer <= 0, drawTimer <= 0 else { return }
        if isAimLab { item.reserve = max(item.reserve, spec.magazine); slots[currentSlot] = item }
        guard item.reserve > 0 else { return }
        reloadTimer = spec.reloadTime
        reloadSoundStage = 0
        zoomLevel = 0
        inspectTimer = 0
        audio.play(.magOut, volume: 0.7)
    }

    func finishReload() {
        guard var item = slots[currentSlot] else { return }
        let spec = item.weapon.spec
        let needed = spec.magazine - item.clip
        let taken = isAimLab ? needed : min(needed, item.reserve)
        item.clip += taken
        if !isAimLab { item.reserve -= taken }
        slots[currentSlot] = item
        audio.play(spec.category == .sniper ? .bolt : .slide, volume: 0.6)
    }

    // MARK: Firing

    func handleWeapon(_ dt: Float) {
        let spec = activeSpec
        let fireHeld = heldActions.contains(.fire)
        let pressed = pendingPressed
        if spec.category == .grenade {
            handleGrenade(pressed: pressed)
            return
        }
        if spec.category == .objective { return }
        if spec.category == .knife {
            if fireHeld && fireCooldown <= 0 && drawTimer <= 0 { knifeAttack(heavy: false) }
            if pressed.contains(.aim) && fireCooldown <= 0 && drawTimer <= 0 { knifeAttack(heavy: true) }
            return
        }
        if pressed.contains(.aim) && drawTimer <= 0 && reloadTimer <= 0 {
            if !spec.zoom.isEmpty {
                zoomLevel = (zoomLevel + 1) % (spec.zoom.count + 1)
                audio.play(.zoom, volume: 0.7)
            } else if spec.silencerToggle, var item = slots[currentSlot] {
                item.silenced.toggle()
                slots[currentSlot] = item
                silencerTimer = 1.3
                drawTimer = 1.3
                audio.play(.slide, volume: 0.5)
            }
        }
        guard fireHeld else {
            triggerReleased = true
            return
        }
        guard fireCooldown <= 0, drawTimer <= 0, reloadTimer <= 0 else { return }
        if !spec.automatic && !triggerReleased { return }
        guard let item = slots[currentSlot] else { return }
        if item.clip <= 0 {
            audio.play(.dryFire)
            triggerReleased = false
            fireCooldown = 0.25
            startReload()
            return
        }
        shoot()
        triggerReleased = false
    }

    func currentInaccuracy() -> Float {
        let spec = activeSpec
        guard spec.category != .knife && spec.category != .grenade else { return 0 }
        let speedFraction = min(1, body.horizontalSpeed / max(spec.speed, 0.1))
        var a = spec.spreadBase + spec.spreadMove * max(0, speedFraction - 0.3) / 0.7
        if !body.onGround { a += spec.spreadAir }
        a += spec.spreadFire * min(recoilShots, 10)
        if body.crouched && body.onGround { a *= spec.crouchFactor }
        if spec.category == .sniper && zoomLevel == 0 { a = max(a, spec.noScopeSpread) }
        if zoomLevel > 0 && spec.category == .rifle { a *= 0.7 }
        let still = speedFraction < 0.15 && body.onGround
        if recoilShots < 0.5 && still && (spec.category != .sniper || zoomLevel > 0) {
            a = spec.spreadBase * spec.firstShotFactor * (body.crouched ? spec.crouchFactor : 1)
        }
        return a
    }

    private func shoot() {
        guard var item = slots[currentSlot] else { return }
        let spec = item.weapon.spec
        item.clip -= 1
        slots[currentSlot] = item
        fireCooldown = spec.fireInterval
        timeSinceShot = 0
        inspectTimer = 0
        let inaccuracy = currentInaccuracy()
        // Bullets leave from where the camera points, kick included, so the crosshair tells the truth.
        let recoil = punch
        recoilShots += 1
        let eye = body.eyePosition
        var hitSomething = false
        for _ in 0..<spec.pellets {
            let angle = rng.unit() * 2 * .pi
            let radius = rng.unit().squareRoot() * inaccuracy
            let dir = MathX.forward(yaw: yaw + recoil.x + cos(angle) * radius, pitch: pitch + recoil.y + sin(angle) * radius)
            let right = MathX.right(yaw: yaw)
            let muzzle = eye + dir * 0.6 + right * 0.12 - Vec3(0, 0.1, 0)
            if fireBullet(origin: eye, direction: dir, spec: spec, tracer: spec.pellets == 1 || rng.unit() < 0.3, shooter: .player, muzzle: muzzle) { hitSomething = true }
        }
        let silenced = item.silenced || spec.sound == .silenced
        hostShots &+= 1
        noise(at: eye, radius: silenced ? 10 : 48, from: .player)
        burstShots += 1
        if hitSomething { burstHits += 1 }
        emit(.shot(hit: hitSomething))
        audio.play(silenced ? .silenced : spec.sound, volume: 0.9)
        muzzleFlash = silenced ? 0.3 : 1
        viewKick = min(1.4, viewKick + (spec.category == .sniper || spec.category == .shotgun ? 1.2 : 0.55))
        shake = max(shake, spec.category == .sniper ? 0.35 : 0.08)
        let right = MathX.right(yaw: yaw)
        let forward = MathX.forward(yaw: yaw, pitch: pitch)
        effects.shell(from: eye + right * 0.2 + forward * 0.35 - Vec3(0, 0.15, 0), right: right, up: Vec3(0, 1, 0), big: spec.category == .shotgun)
        if spec.category == .sniper {
            zoomLevel = 0
            boltTimer = 0.45
        }
        stats.update {
            $0.shots += 1
            $0.weaponShots[spec.id.rawValue, default: 0] += 1
            if hitSomething { $0.hits += 1 }
        }
        if isAimLab && aimPhase == .running {
            aimShots += 1
            if hitSomething { aimHits += 1 }
        }
        #if os(iOS)
        Haptics.tap(.light, intensity: spec.category == .sniper ? 1 : 0.5)
        #endif
    }

    private enum EntityHit {
        case dummy(Int, HitZone)
        case target(Int)
        case bot(Int, HitZone)
        case player(HitZone)
        case hostage(Int)
    }

    /// Hitscan bullet: hits dummies and targets, goes through thin wood and glass, breaks what can break.
    /// Returns true if it hit a body or target.
    @discardableResult
    func fireBullet(origin: Vec3, direction: Vec3, spec: WeaponSpec, tracer: Bool, shooter: Combatant = .player, muzzle: Vec3? = nil) -> Bool {
        let maxDistance: Float = 180
        var entityHits: [(Float, EntityHit)] = []
        if shooter == .player {
            for (i, d) in dummies.enumerated() {
                if let hit = d.intersect(origin: origin, direction: direction) { entityHits.append((hit.distance, .dummy(i, hit.zone))) }
            }
            for (i, t) in targets.enumerated() where t.alive {
                if let d = t.intersect(origin: origin, direction: direction) { entityHits.append((d, .target(i))) }
            }
        }
        for (i, b) in bots.enumerated() where !isNetClient && b.alive && shooter != .bot(i) && (canHurt(shooter, .bot(i)) || !hasMatch) {
            if let hit = SoldierShape.intersect(position: b.body.position, yaw: b.yaw, crouch: b.body.crouchBlend, origin: origin, direction: direction) {
                entityHits.append((hit.distance, .bot(i, hit.zone)))
            }
        }
        if !isNetClient && shooter != .player && !dead && canHurt(shooter, .player) {
            if let hit = SoldierShape.intersect(position: body.position, yaw: yaw, crouch: body.crouchBlend, origin: origin, direction: direction) {
                entityHits.append((hit.distance, .player(hit.zone)))
            }
        }
        for (i, h) in hostages.enumerated() where !isNetClient && h.alive && !h.rescued {
            if let hit = SoldierShape.intersect(position: h.body.position, yaw: h.yaw, crouch: h.leader == nil ? 1 : 0, origin: origin, direction: direction) {
                entityHits.append((hit.distance, .hostage(i)))
            }
        }
        entityHits.sort { $0.0 < $1.0 }
        var damage = spec.damage
        var penetrations = spec.penetration
        var wallbang = false
        var endPoint = origin + direction * maxDistance
        var stopped = false
        var hitEntity = false
        var entityIndex = 0

        func processEntities(before limit: Float) -> Bool {
            while entityIndex < entityHits.count && entityHits[entityIndex].0 < limit {
                let (distance, hit) = entityHits[entityIndex]
                entityIndex += 1
                let point = origin + direction * distance
                let ranged = damage * pow(spec.rangeModifier, distance / 10)
                switch hit {
                case .dummy(let i, let zone):
                    damageDummy(i, zone: zone, amount: ranged, spec: spec, direction: direction, point: point, wallbang: wallbang)
                case .target(let i):
                    hitTarget(i, at: point)
                case .bot(let i, let zone):
                    damageBot(i, zone: zone, amount: ranged * hurtScale(shooter, .bot(i)), weapon: spec.id, attacker: shooter, direction: direction, point: point, wallbang: wallbang)
                case .player(let zone):
                    playerHit(zone: zone, amount: ranged * hurtScale(shooter, .player), spec: spec, attacker: shooter, direction: direction, wallbang: wallbang)
                case .hostage(let i):
                    damageHostage(i, amount: ranged, attacker: shooter, point: point, direction: direction)
                }
                hitEntity = true
                endPoint = point
                return true
            }
            return false
        }

        VoxelRaycast.traverse(origin: origin, direction: direction, maxDistance: maxDistance, isSolid: { x, y, z in
            world.isSolid(x, y, z)
        }, visit: { hit in
            if processEntities(before: hit.distance) {
                stopped = true
                return false
            }
            let block = world.block(at: hit.block)
            let info = block.info
            let normal = Vec3(Float(hit.normal.x), Float(hit.normal.y), Float(hit.normal.z))
            effects.impact(at: hit.point, normal: normal, color: info.particleColor, material: info.material)
            let sound: SoundID = info.material == .metal ? .impactMetal : (info.material == .wood ? .impactWood : .impactStone)
            if shooter == .player || simd_distance(hit.point, body.position) < 25 { audio.play(sound, at: hit.point, volume: 0.6) }
            if info.material != .glass && info.material != .foliage && hit.normal != SIMD3<Int>(0, 0, 0) {
                effects.addDecal(Decal(position: hit.point, normal: hit.normal, block: hit.block, size: spec.category == .shotgun ? 0.07 : 0.1,
                                       color: info.particleColor * 0.25))
            }
            if info.hitPoints > 0 {
                if world.damageBlock(hit.block.x, hit.block.y, hit.block.z, amount: Int(damage)) {
                    breakBlock(hit.block, info: info)
                }
            }
            if info.penetration > 0 && penetrations > 0 {
                damage *= info.penetration
                penetrations -= 1
                wallbang = true
                return true
            }
            endPoint = hit.point
            stopped = true
            return false
        })
        if !stopped { _ = processEntities(before: maxDistance) }
        if tracer {
            let start = muzzle ?? origin + direction * 0.6
            if simd_distance(start, endPoint) > 2 { effects.addTracer(from: start, to: endPoint) }
        }
        return hitEntity
    }

    func breakBlock(_ pos: BlockPos, info: BlockInfo) {
        effects.blockBreak(pos, color: info.particleColor, glass: info.material == .glass)
        audio.play(info.material == .glass ? .glassBreak : .crateBreak, at: pos.center)
        if info.material == .glass { stats.update { $0.glassBroken += 1 } }
    }

    func damageDummy(_ i: Int, zone: HitZone, amount: Float, spec: WeaponSpec, direction: Vec3, point: Vec3, wallbang: Bool, explosive: Bool = false) {
        guard dummies.indices.contains(i), dummies[i].alive else { return }
        var d = dummies[i]
        var dealt = explosive ? amount : amount * zone.multiplier
        let protected = zone.armoured && (zone != .head || d.helmet)
        if d.armor > 0 && protected {
            let reduced = dealt * (explosive ? 0.5 : spec.armorPenetration)
            d.armor = max(0, d.armor - (dealt - reduced) / 2)
            dealt = reduced
        }
        let before = d.health
        d.health -= dealt
        d.hitFlash = 1
        effects.blood(at: point, direction: direction, headshot: zone == .head)
        let headshot = zone == .head && !explosive
        hitMarkerTimer = 1
        headshotMarker = headshot
        audio.play(headshot ? .headshot : .hitFlesh, volume: 0.8)
        audio.play(.hitMarker, volume: 0.5)
        if settings.showDamage {
            damageFeed.append(DamageEntry(amount: Int(min(before, dealt).rounded()), zoneKey: explosive ? "zone.part.blast" : "zone.part.\(zone)", headshot: headshot, time: clock))
            if damageFeed.count > 4 { damageFeed.removeFirst() }
        }
        stats.update { $0.damage += Int(min(before, dealt)) }
        if d.health <= 0 {
            d.alive = false
            d.health = 0
            d.deathTimer = 0
            addKill(killer: L10n.string("hud.you"), victim: L10n.format("hud.dummy", d.index + 1), weapon: spec.id, headshot: headshot, wallbang: wallbang, playerKill: true)
            notePlayerKill(headshot: headshot)
            emit(.dummyKilled(headshot: headshot, wallbang: wallbang))
            audio.play(.killConfirm, volume: 0.6)
            stats.update {
                $0.kills += 1
                if headshot { $0.headshots += 1 }
                if wallbang { $0.wallbangs += 1 }
                $0.weaponKills[spec.id.rawValue, default: 0] += 1
            }
            money = min(16000, money + spec.killReward)
        }
        dummies[i] = d
    }

    private func knifeAttack(heavy: Bool) {
        let spec = activeSpec
        fireCooldown = heavy ? 1.0 : spec.fireInterval
        knifeTimer = heavy ? 0.5 : 0.35
        knifeHeavy = heavy
        audio.play(.knifeSwing, volume: 0.7)
        let eye = body.eyePosition
        let dir = MathX.forward(yaw: yaw, pitch: pitch)
        let range: Float = heavy ? 1.5 : 1.8
        var best: (Int, HitZone, Float)?
        for (i, d) in dummies.enumerated() {
            if let hit = d.intersect(origin: eye, direction: dir), hit.distance < range, hit.distance < (best?.2 ?? .greatestFiniteMagnitude) {
                best = (i, hit.zone, hit.distance)
            }
        }
        let wall = VoxelRaycast.first(origin: eye, direction: dir, maxDistance: range) { x, y, z in world.isSolid(x, y, z) }
        var bestBot: (Int, HitZone, Float)?
        for (i, b) in bots.enumerated() where b.alive && hostile(.player, .bot(i)) {
            if let hit = SoldierShape.intersect(position: b.body.position, yaw: b.yaw, crouch: b.body.crouchBlend, origin: eye, direction: dir),
               hit.distance < range, hit.distance < (bestBot?.2 ?? .greatestFiniteMagnitude) {
                bestBot = (i, hit.zone, hit.distance)
            }
        }
        if let bb = bestBot, bb.2 < (wall?.distance ?? .greatestFiniteMagnitude), bb.2 < (best?.2 ?? .greatestFiniteMagnitude) {
            // A heavy stab in the back kills.
            let behind = simd_dot(MathX.forward(yaw: bots[bb.0].yaw, pitch: 0), MathX.forward(yaw: yaw, pitch: 0)) > 0.5
            let damage: Float = heavy ? (behind ? 180 : 65) : (behind ? 90 : 40)
            damageBot(bb.0, zone: bb.1 == .head ? .head : .chest, amount: damage / (bb.1 == .head ? 4 : 1), weapon: .knife, attacker: .player,
                      direction: dir, point: eye + dir * bb.2, wallbang: false)
            audio.play(.knifeHit, volume: 0.8)
        } else if let best, best.2 < (wall?.distance ?? .greatestFiniteMagnitude) {
            let damage: Float = heavy ? 65 : 40
            damageDummy(best.0, zone: best.1 == .head ? .head : .chest, amount: damage / (best.1 == .head ? 4 : 1), spec: spec,
                        direction: dir, point: eye + dir * best.2, wallbang: false)
            audio.play(.knifeHit, volume: 0.8)
        } else if let wall {
            let info = world.block(at: wall.block).info
            let normal = Vec3(Float(wall.normal.x), Float(wall.normal.y), Float(wall.normal.z))
            effects.impact(at: wall.point, normal: normal, color: info.particleColor, material: info.material)
            audio.play(.knifeHit, at: wall.point, volume: 0.6)
            if info.hitPoints > 0 && world.damageBlock(wall.block.x, wall.block.y, wall.block.z, amount: heavy ? 60 : 35) {
                breakBlock(wall.block, info: info)
            }
        }
    }

    // MARK: Buying, dropping and picking up

    func purchaseIssue(_ id: WeaponID) -> String? {
        let spec = id.spec
        if !canBuyNow { return "buy.unavailable" }
        if spec.team != .both && mode != .freeTraining && (spec.team == .terrorist) != (playerTeam == .terrorist) { return "buy.teamOnly" }
        if !vipMayBuy(id, by: .player) { return "buy.unavailable" }
        if spec.category == .grenade && ((grenades[id] ?? 0) >= id.grenadeCap || grenades.values.reduce(0, +) >= MatchRules.maxGrenades) { return "buy.full" }
        if !hud.infiniteMoney && money < spec.price { return "buy.notEnough" }
        return nil
    }

    func purchaseIssue(_ item: Equipment) -> String? {
        if !canBuyNow { return "buy.unavailable" }
        if item == .defuseKit && playerTeam == .terrorist && mode != .freeTraining { return "buy.teamOnly" }
        switch item {
        case .kevlar: if armor >= 100 { return "buy.owned" }
        case .kevlarHelmet: if armor >= 100 && helmet { return "buy.owned" }
        case .defuseKit: if defuseKit { return "buy.owned" }
        case .nightVision: if hasNightVision { return "buy.owned" }
        }
        if !hud.infiniteMoney && money < item.price { return "buy.notEnough" }
        return nil
    }

    @discardableResult
    func buy(_ id: WeaponID) -> Bool {
        let spec = id.spec
        let free = hud.infiniteMoney
        guard purchaseIssue(id) == nil else { audio.play(.deny); return false }
        if isNetClient {
            NetworkService.shared.send(.buyWeapon(id.rawValue), reliable: true)
            audio.play(.buy)
            return true
        }
        guard spec.team == .both || mode == .freeTraining || (spec.team == .terrorist) == (playerTeam == .terrorist) else { audio.play(.deny); return false }
        guard vipMayBuy(id, by: .player) else { audio.play(.deny); return false }
        if spec.category == .grenade {
            let carried = grenades.values.reduce(0, +)
            guard (grenades[id] ?? 0) < id.grenadeCap, carried < MatchRules.maxGrenades else { audio.play(.deny); return false }
            grenades[id, default: 0] += 1
        } else {
            let slot = spec.category.slot
            if let existing = slots[slot] {
                if existing.weapon == id {
                    slots[slot] = InventoryItem(id)
                } else {
                    spawnPickup(existing)
                    slots[slot] = InventoryItem(id)
                }
            } else {
                slots[slot] = InventoryItem(id)
            }
            if currentSlot == slot { weaponChanged() } else { select(slot: slot) }
        }
        if !free { money -= spec.price }
        audio.play(.buy)
        hudTimer = 1
        updateHUD(dt: 0)
        emit(.bought(id))
        return true
    }

    @discardableResult
    func buy(_ item: Equipment) -> Bool {
        let free = hud.infiniteMoney
        guard purchaseIssue(item) == nil else { audio.play(.deny); return false }
        if isNetClient {
            NetworkService.shared.send(.buyEquipment(item.rawValue), reliable: true)
            audio.play(.buy)
            return true
        }
        if item == .defuseKit && playerTeam == .terrorist && mode != .freeTraining { audio.play(.deny); return false }
        switch item {
        case .kevlar:
            guard armor < 100 else { audio.play(.deny); return false }
            armor = 100
        case .kevlarHelmet:
            guard armor < 100 || !helmet else { audio.play(.deny); return false }
            armor = 100
            helmet = true
        case .defuseKit:
            guard !defuseKit else { audio.play(.deny); return false }
            defuseKit = true
        case .nightVision:
            guard !hasNightVision else { audio.play(.deny); return false }
            hasNightVision = true
        }
        if !free { money -= item.price }
        audio.play(.buy)
        hudTimer = 1
        updateHUD(dt: 0)
        emit(.boughtEquipment(item))
        return true
    }

    private func spawnPickup(_ item: InventoryItem) {
        let forward = MathX.forward(yaw: yaw, pitch: 0)
        pickups.append(Pickup(weapon: item.weapon, clip: item.clip, reserve: item.reserve, silenced: item.silenced,
                              position: body.eyePosition + forward * 0.5 - Vec3(0, 0.3, 0),
                              velocity: forward * 3.5 + Vec3(0, 2, 0) + body.velocity * 0.5, yaw: yaw + 0.4))
        if pickups.count > 30 { pickups.removeFirst() }
    }

    private func dropCurrent() {
        guard currentSlot == 1 || currentSlot == 2, let item = slots[currentSlot] else { return }
        spawnPickup(item)
        slots[currentSlot] = nil
        audio.play(.draw, volume: 0.4)
        let next = [1, 2, 3].first { slots[$0] != nil } ?? 3
        currentSlot = next
        weaponChanged()
    }

    func nearestPickup() -> Pickup? {
        pickups.filter { $0.age > 0.6 && vipMayBuy($0.weapon, by: .player) && simd_distance($0.position, body.position + Vec3(0, 0.3, 0)) < 1.4 }
            .min { simd_distance($0.position, body.position) < simd_distance($1.position, body.position) }
    }

    func collectPickups() {
        guard !dead else { return }
        for (i, p) in pickups.enumerated() where p.age > 0.6 && vipMayBuy(p.weapon, by: .player) && simd_distance(p.position, body.position + Vec3(0, 0.3, 0)) < 1.2 {
            let slot = p.weapon.spec.category.slot
            if slots[slot] == nil {
                var item = InventoryItem(p.weapon)
                item.clip = p.clip
                item.reserve = p.reserve
                item.silenced = p.silenced
                slots[slot] = item
                pickups.remove(at: i)
                audio.play(.draw, volume: 0.7)
                return
            }
        }
    }

    private func useNearest() {
        guard let p = nearestPickup(), let index = pickups.firstIndex(where: { $0.position == p.position && $0.weapon == p.weapon }) else { return }
        let slot = p.weapon.spec.category.slot
        pickups.remove(at: index)
        if let existing = slots[slot] { spawnPickup(existing) }
        var item = InventoryItem(p.weapon)
        item.clip = p.clip
        item.reserve = p.reserve
        item.silenced = p.silenced
        slots[slot] = item
        currentSlot = slot
        weaponChanged()
    }
}
