//
//  BotBrain.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import simd

/// Radio lines: three menus of five, written for this game.
enum RadioMessage: String, CaseIterable {
    case coverMe, takePoint, holdPosition, regroup, followMe
    case goA, goB, fallBack, stickTogether, pushNow
    case affirmative, enemySpotted, needBackup, sectorClear, inPosition

    var textKey: String { "radio.\(rawValue)" }

    static func menu(_ n: Int) -> [RadioMessage] {
        let all = allCases
        let start = (max(1, min(3, n)) - 1) * 5
        return Array(all[start..<start + 5])
    }
}

/// How bots think, move, shoot, buy and react.
extension GameSession {
    // MARK: Plans

    /// Picks a site for the attackers and splits the defenders between sites at the start of a round.
    func assignBotPlans() {
        let siteCount = max(1, world.sites.count)
        let attackSite = rng.int(siteCount)
        var defenderIndex = 0
        for i in bots.indices {
            if bots[i].team == .terrorist {
                bots[i].targetSite = attackSite
            } else {
                bots[i].targetSite = defenderIndex % siteCount
                defenderIndex += 1
            }
        }
    }

    /// Chooses where a bot should go next.
    func planBot(_ i: Int) {
        guard bots.indices.contains(i), bots[i].alive, !bots[i].saving else { return }
        var b = bots[i]
        b.path = []
        b.pathIndex = 0
        b.holdPoint = nil
        switch mode {
        case .bombDefusal, .wingman:
            b.goal = bombGoal(for: b, index: i)
        case .hostageRescue:
            b.goal = hostageGoal(for: b, index: i)
        case .escort:
            b.goal = b.team == .terrorist ? escortGoal(for: b, index: i) : bombGoal(for: b, index: i)
        case .kingOfTheHill:
            b.goal = hillGoal(for: b)
        case .captureTheFlag:
            b.goal = flagGoal(for: b, index: i)
        case .survival:
            b.goal = survivalGoal(for: b) ?? roamGoal(for: b)
        default:
            b.goal = roamGoal(for: b)
        }
        b.state = .moving
        bots[i] = b
    }

    private func siteCenter(_ s: Int) -> Vec3 {
        world.sites.indices.contains(s) ? world.sites[s].center : world.center
    }

    private func bombGoal(for b: Bot, index i: Int) -> Vec3? {
        switch bomb {
        case .planted(_, let p):
            return b.team == .counterTerrorist ? p : p + Vec3(rng.range(-6, 6), 0, rng.range(-6, 6))
        case .dropped(let p):
            if b.team == .terrorist {
                let nearest = bots.indices.filter { bots[$0].alive && bots[$0].team == .terrorist }
                    .min { simd_distance(bots[$0].body.position, p) < simd_distance(bots[$1].body.position, p) }
                if nearest == i { return p }
            }
        default:
            break
        }
        if b.team == .terrorist {
            let c = siteCenter(b.targetSite)
            if b.hasBomb { return c }
            return c + Vec3(rng.range(-4, 4), 0, rng.range(-4, 4))
        }
        let spots = world.holdSpots.indices.contains(b.targetSite) ? world.holdSpots[b.targetSite] : []
        if !spots.isEmpty {
            let pick = spots[(b.id + match.round) % spots.count]
            return pick.position
        }
        return siteCenter(b.targetSite) + Vec3(rng.range(-3, 3), 0, rng.range(-3, 3))
    }

    private func hostageGoal(for b: Bot, index i: Int) -> Vec3? {
        if b.team == .counterTerrorist {
            if let h = b.escortHostage, hostages.indices.contains(h), hostages[h].alive, !hostages[h].rescued, hostages[h].leader == .bot(i) {
                return world.rescueZones.first.map { Vec3(Float($0.minX + $0.maxX) / 2 + 0.5, hostages[h].body.position.y, Float($0.minZ + $0.maxZ) / 2 + 0.5) }
            }
            let free = hostages.indices.filter { hostages[$0].alive && !hostages[$0].rescued && hostages[$0].leader == nil }
            if let h = free.min(by: { simd_distance(hostages[$0].body.position, b.body.position) < simd_distance(hostages[$1].body.position, b.body.position) }) {
                return hostages[h].body.position
            }
            return roamGoal(for: b)
        }
        if let h = hostages.indices.filter({ hostages[$0].alive && !hostages[$0].rescued }).randomElementDeterministic(&rng) {
            return hostages[h].body.position + Vec3(rng.range(-5, 5), 0, rng.range(-5, 5))
        }
        return roamGoal(for: b)
    }

    private func roamGoal(for b: Bot) -> Vec3? {
        if clock - b.heardTime < 6, let heard = b.heardPosition { return heard }
        if let last = b.lastSeenPosition, clock - b.lastSeenTime < 8 { return last }
        if !world.zones.isEmpty {
            let z = world.zones[rng.int(world.zones.count)]
            let x = Float(rng.int(max(1, z.maxX - z.minX + 1)) + z.minX) + 0.5
            let zz = Float(rng.int(max(1, z.maxZ - z.minZ + 1)) + z.minZ) + 0.5
            return Vec3(x, b.body.position.y, zz)
        }
        return world.center
    }

    // MARK: Buying

    func botBuy(_ i: Int) {
        guard mode.usesEconomy else { return }
        var b = bots[i]
        let team = b.team
        let teamMoney = bots.filter { $0.team == team }.map(\.money)
        let average = teamMoney.isEmpty ? b.money : teamMoney.reduce(0, +) / teamMoney.count
        let pistolRound = match.round == 1 || match.round == halftime + 1
        let eco = !pistolRound && average < 2_200 && (match.lossStreak[team] ?? 0) < 3 && b.primary == nil
        func spend(_ cost: Int) -> Bool {
            guard b.money >= cost else { return false }
            b.money -= cost
            return true
        }
        let escorted = isVIP(.bot(i))
        if b.primary == nil && !pistolRound && !eco && !escorted {
            let rifle: WeaponID = team == .terrorist ? .ak47 : .m4a1
            if b.prefersSniper && b.money >= WeaponID.awp.spec.price + 1_000, spend(WeaponID.awp.spec.price) {
                b.primary = InventoryItem(.awp)
            } else if b.money >= rifle.spec.price + 650, spend(rifle.spec.price) {
                b.primary = InventoryItem(rifle)
            } else {
                let cheap: WeaponID = team == .terrorist ? (b.money >= 2_000 ? .galil : .mac10) : (b.money >= 2_250 ? .famas : .tmp)
                if b.money >= cheap.spec.price + 400, spend(cheap.spec.price) { b.primary = InventoryItem(cheap) }
            }
        }
        if b.armor < 50 {
            if b.money >= 1_000 + (pistolRound ? 0 : 200), !pistolRound, spend(1_000) {
                b.armor = 100
                b.helmet = true
            } else if b.money >= 650, (pistolRound && b.aggression > 0.4) || !eco, spend(650) {
                b.armor = 100
            }
        }
        if pistolRound && b.money >= 700 && b.aggression > 0.7 && b.pistol?.weapon == team.startPistol, spend(700) {
            b.pistol = InventoryItem(.deagle)
        }
        if team == .counterTerrorist && !b.defuseKit && b.money >= 400 && !eco, spend(200) { b.defuseKit = true }
        if !eco && b.difficulty != .beginner && !escorted {
            var order: [WeaponID] = rng.unit() < 0.5 ? [.smokeGrenade, .flashbang, .heGrenade] : [.heGrenade, .flashbang, .smokeGrenade]
            if b.aggression < 0.5 || team == .counterTerrorist { order.insert(.incendiary, at: rng.unit() < 0.5 ? 0 : order.count) }
            for g in order where (b.grenades[g] ?? 0) == 0 && b.money >= g.spec.price + 300 && rng.unit() < 0.4 + b.skill.grenadeChance * 0.6 {
                if spend(g.spec.price) { b.grenades[g] = 1 }
            }
        }
        b.slot = b.primary != nil ? 1 : 2
        b.state = .moving
        bots[i] = b
    }

    // MARK: Radio

    func botsHear(_ message: RadioMessage) {
        let mates = bots.indices.filter { bots[$0].alive && !hostile(.player, .bot($0)) }
        guard !mates.isEmpty else { return }
        switch message {
        case .followMe, .coverMe, .stickTogether:
            for i in mates where simd_distance(bots[i].body.position, body.position) < 30 {
                bots[i].followTarget = .player
                bots[i].state = .following
            }
        case .holdPosition, .inPosition:
            for i in mates { bots[i].followTarget = nil; bots[i].holdPoint = bots[i].body.position; bots[i].state = .holding; bots[i].holdTimer = 12 }
        case .regroup, .fallBack:
            for i in mates { bots[i].followTarget = nil; bots[i].goal = body.position; bots[i].path = []; bots[i].state = .moving }
        case .goA, .goB:
            let site = message == .goA ? 0 : min(1, world.sites.count - 1)
            for i in mates { bots[i].followTarget = nil; bots[i].targetSite = site; planBot(i) }
        case .pushNow, .takePoint:
            for i in mates { bots[i].followTarget = nil; bots[i].aggression = min(1, bots[i].aggression + 0.3); planBot(i) }
        case .needBackup, .enemySpotted:
            for i in mates.prefix(2) { bots[i].followTarget = nil; bots[i].goal = body.position; bots[i].path = []; bots[i].state = .moving }
        case .affirmative, .sectorClear:
            break
        }
        // One teammate answers.
        if let i = mates.first(where: { bots[$0].skill.talks }) ?? mates.first, message != .affirmative {
            botSay(i, .affirmative)
        }
    }

    func botSay(_ i: Int, _ message: RadioMessage, extra: String? = nil) {
        guard !hostile(.player, .bot(i)), bots[i].radioCooldown <= 0 else { return }
        bots[i].radioCooldown = 6
        var text = L10n.string(message.textKey)
        if let extra { text += " · " + extra }
        addChat(text, sender: bots[i].name, team: bots[i].team)
        audio.play(.radio, volume: Float(settings.voiceVolume) * 0.6)
    }

    // MARK: Damage

    // swiftlint:disable:next function_parameter_count
    func damageBot(_ i: Int, zone: HitZone, amount: Float, weapon: WeaponID, attacker: Combatant?, direction: Vec3, point: Vec3,
                   wallbang: Bool, explosive: Bool = false) {
        guard bots.indices.contains(i), bots[i].alive, bots[i].spawnProtection <= 0, !matchOver else { return }
        var b = bots[i]
        let spec = weapon.spec
        var dealt = explosive ? amount : amount * zone.multiplier
        let protected = zone.armoured && (zone != .head || b.helmet)
        if b.armor > 0 && protected && weapon != .c4 {
            let reduced = dealt * (explosive ? 0.5 : spec.armorPenetration)
            b.armor = max(0, b.armor - (dealt - reduced) / 2)
            dealt = reduced
        }
        let before = b.health
        b.health -= dealt
        b.hitFlash = 1
        let real = min(before, dealt)
        if let attacker { b.damageTakenFrom[attacker, default: 0] += real }
        if attacker == .player && !hostile(.player, .bot(i)) && clock - friendlyWarningAt > 3 {
            friendlyWarningAt = clock
            addChat(L10n.string("chat.friendlyHit"), sender: nil, team: playerTeam)
        }
        if case .bot(let a)? = attacker, bots.indices.contains(a), let peer = bots[a].remotePeer {
            netEvent(.hit(headshot: zone == .head && !explosive, damage: Int(real.rounded())), to: peer)
        }
        if let peer = b.remotePeer {
            let from = attacker.map(position(of:)) ?? point
            netEvent(.hurt(fromX: from.x, fromZ: from.z, amount: real), to: peer)
        }
        effects.blood(at: point, direction: direction, headshot: zone == .head && !explosive)
        let headshot = zone == .head && !explosive
        // A hit makes the bot turn towards the shooter.
        if let attacker, b.enemy == nil {
            b.lastSeenPosition = position(of: attacker)
            b.lastSeenTime = clock
            b.reactionTimer = min(b.reactionTimer, b.skill.reaction * 0.6)
        }
        if attacker == .player {
            hitMarkerTimer = 1
            headshotMarker = headshot
            audio.play(headshot ? .headshot : .hitFlesh, volume: 0.8)
            audio.play(.hitMarker, volume: 0.5)
            if settings.showDamage {
                damageFeed.append(DamageEntry(amount: Int(real.rounded()), zoneKey: explosive ? "zone.part.blast" : "zone.part.\(zone)", headshot: headshot, time: clock))
                if damageFeed.count > 4 { damageFeed.removeFirst() }
            }
            playerLine.damage += Int(real)
            stats.update { $0.damage += Int(real) }
        } else if simd_distance(point, body.position) < 20 {
            audio.play(headshot ? .headshot : .hitFlesh, at: point, volume: 0.5)
        }
        bots[i] = b
        if b.health <= 0 { killBot(i, attacker: attacker, weapon: weapon, headshot: headshot, wallbang: wallbang) }
    }

    private func killBot(_ i: Int, attacker: Combatant?, weapon: WeaponID, headshot: Bool, wallbang: Bool) {
        var b = bots[i]
        b.alive = false
        b.health = 0
        b.deathTimer = 0
        b.line.deaths += 1
        b.state = .dead
        b.path = []
        if let h = b.escortHostage, hostages.indices.contains(h) { hostages[h].leader = nil }
        let dropPosition = b.body.position + Vec3(0, 0.8, 0)
        if isRoundBased, let item = b.primary ?? b.pistol {
            pickups.append(Pickup(weapon: item.weapon, clip: item.clip, reserve: item.reserve, silenced: item.silenced,
                                  position: dropPosition, velocity: Vec3(rng.range(-1, 1), 2, rng.range(-1, 1)), yaw: b.yaw))
            b.primary = nil
            b.pistol = nil
            b.grenades = [:]
            b.armor = 0
            b.helmet = false
            b.defuseKit = false
        }
        let hadBomb = b.hasBomb
        bots[i] = b
        if hadBomb { dropBomb(from: dropPosition) }
        let killer = attacker.map(name(of:)) ?? bots[i].name
        let throughSmoke = attacker == .player && smokes.contains { $0.blocks(from: body.eyePosition, to: bots[i].body.position + Vec3(0, 1.2, 0)) }
        addKill(killer: killer, victim: bots[i].name, weapon: weapon, headshot: headshot, wallbang: wallbang, playerKill: attacker == .player)
        if let attacker { creditKill(attacker: attacker, victimTeam: bots[i].team, weapon: weapon, headshot: headshot) }
        creditAssists(victimDamage: bots[i].damageTakenFrom, killer: attacker, victimTeam: bots[i].team)
        if attacker == .player && hostile(.player, .bot(i)) {
            audio.play(.killConfirm, volume: 0.6)
            stats.update {
                $0.kills += 1
                if headshot { $0.headshots += 1 }
                if wallbang { $0.wallbangs += 1 }
                $0.weaponKills[weapon.rawValue, default: 0] += 1
            }
            emit(.kill(weapon: weapon, headshot: headshot, wallbang: wallbang, throughSmoke: throughSmoke))
        }
        // A teammate calls it out.
        if mode.hasTeams, let mate = bots.indices.first(where: { bots[$0].alive && bots[$0].team == bots[i].team && bots[$0].team == playerTeam && $0 != i }) {
            botSay(mate, .needBackup, extra: zoneName(at: bots[i].body.position))
        }
    }

    /// A bullet from another soldier hitting the local player.
    // swiftlint:disable:next function_parameter_count
    func playerHit(zone: HitZone, amount: Float, spec: WeaponSpec, attacker: Combatant, direction: Vec3, wallbang: Bool) {
        var dealt = amount * zone.multiplier
        let protected = zone.armoured && (zone != .head || helmet)
        if armor > 0 && protected {
            let reduced = dealt * spec.armorPenetration
            armor = max(0, armor - (dealt - reduced) / 2)
            dealt = reduced
        }
        punch += Vec2(rng.range(-0.01, 0.01), 0.02) * min(1, dealt / 30)
        effects.blood(at: body.eyePosition - Vec3(0, zone == .head ? 0 : 0.5, 0) + direction * 0.2, direction: direction, headshot: zone == .head)
        let source = attacker == .player ? body.eyePosition : position(of: attacker) + Vec3(0, 1.5, 0)
        damagePlayer(dealt, from: source, attacker: attacker, weapon: spec.id, headshot: zone == .head, wallbang: wallbang)
    }

    func zoneName(at p: Vec3) -> String? {
        world.zone(at: p).map { L10n.string($0.key) }
    }

    // MARK: Update

    func updateBots(_ dt: Float) {
        for i in bots.indices {
            guard bots[i].alive else { continue }
            if bots[i].remotePeer != nil {
                bots[i].spawnProtection = max(0, bots[i].spawnProtection - dt)
                bots[i].fireCooldown = max(0, bots[i].fireCooldown - dt)
                bots[i].drawTimer = max(0, bots[i].drawTimer - dt)
                bots[i].timeSinceShot += dt
                if bots[i].timeSinceShot > bots[i].weapon.spec.fireInterval * 1.5 {
                    bots[i].recoilShots = max(0, bots[i].recoilShots - bots[i].weapon.spec.recoilRecovery * dt)
                }
                if bots[i].reloadTimer > 0 {
                    bots[i].reloadTimer -= dt
                    if bots[i].reloadTimer <= 0, var item = bots[i].item {
                        let take = min(item.weapon.spec.magazine - item.clip, item.reserve)
                        item.clip += take
                        item.reserve -= take
                        bots[i].item = item
                    }
                }
                applyRemote(i, dt: dt)
                continue
            }
            bots[i].spawnProtection = max(0, bots[i].spawnProtection - dt)
            bots[i].flashBlind = max(0, bots[i].flashBlind - dt)
            bots[i].radioCooldown = max(0, bots[i].radioCooldown - dt)
            bots[i].grenadeCooldown = max(0, bots[i].grenadeCooldown - dt)
            bots[i].fireCooldown = max(0, bots[i].fireCooldown - dt)
            bots[i].drawTimer = max(0, bots[i].drawTimer - dt)
            bots[i].timeSinceShot += dt
            let spec = bots[i].weapon.spec
            if bots[i].timeSinceShot > spec.fireInterval * 1.5 {
                bots[i].recoilShots = max(0, bots[i].recoilShots - spec.recoilRecovery * dt)
            }
            if bots[i].reloadTimer > 0 {
                bots[i].reloadTimer -= dt
                if bots[i].reloadTimer <= 0, var item = bots[i].item {
                    let need = item.weapon.spec.magazine - item.clip
                    let take = min(need, item.reserve)
                    item.clip += take
                    item.reserve -= take
                    bots[i].item = item
                }
            }
            if frozen {
                _ = bots[i].body.step(intent: MoveIntent(yaw: bots[i].yaw), maxSpeed: 0, dt: dt, world: world)
                continue
            }
            bots[i].thinkTimer -= dt
            if bots[i].thinkTimer <= 0 {
                bots[i].thinkTimer = 0.12 + rng.range(0, 0.06)
                perceive(i)
                decide(i)
            }
            act(i, dt: dt)
        }
    }

    /// Looks for the nearest visible enemy.
    private func perceive(_ i: Int) {
        var b = bots[i]
        let eye = b.eye
        let forward = MathX.forward(yaw: b.yaw, pitch: 0)
        var best: (Combatant, Float, Vec3)?
        var candidates: [(Combatant, Vec3, Float)] = []
        if !dead && hostile(.bot(i), .player) && !matchOver { candidates.append((.player, body.position, body.crouchBlend)) }
        for (j, o) in bots.enumerated() where o.alive && hostile(.bot(i), .bot(j)) {
            candidates.append((.bot(j), o.body.position, o.body.crouchBlend))
        }
        let blind = b.flashBlind > 0.6
        for (who, pos, crouch) in candidates {
            let distance = simd_distance(pos, b.body.position)
            guard distance < 95 && !blind else { continue }
            let flat = simd_normalize(Vec3(pos.x - eye.x, 0, pos.z - eye.z) + Vec3(0.0001, 0, 0))
            let angle = acos(MathX.clamp(simd_dot(flat, forward), -1, 1))
            let recentlyHit = clock - b.lastSeenTime < 1 && b.lastSeenPosition.map { simd_distance($0, pos) < 6 } == true
            guard angle < b.skill.fieldOfView / 2 || distance < 3 || recentlyHit else { continue }
            for point in SoldierShape.sightPoints(position: pos, crouch: crouch) where world.lineOfSight(from: eye, to: point) {
                if smokes.contains(where: { $0.blocks(from: eye, to: point) }) { continue }
                if distance < (best?.1 ?? .greatestFiniteMagnitude) { best = (who, distance, point) }
                break
            }
        }
        let hadEnemy = b.enemyVisible
        if let best {
            if b.enemy != best.0 || !hadEnemy {
                b.reactionTimer = b.skill.reaction * (0.8 + rng.unit() * 0.5) * (b.flashBlind > 0 ? 1.8 : 1)
                b.aimOffset = Vec2(rng.range(-1, 1), rng.range(-1, 1)) * b.skill.aimError * 4
            }
            b.enemy = best.0
            b.enemyVisible = true
            b.lastSeenPosition = position(of: best.0)
            b.lastSeenTime = clock
            if hostile(.bot(i), .player) && best.0 == .player { spotted[i] = clock }
            if case .bot(let j) = best.0, !hostile(.bot(i), .player) { spotted[j] = clock }
            if !hadEnemy && !hostile(.bot(i), .player) && b.skill.talks {
                bots[i] = b
                botSay(i, .enemySpotted, extra: zoneName(at: position(of: best.0)))
                b = bots[i]
            }
        } else {
            b.enemyVisible = false
            if let e = b.enemy, !isAlive(e) { b.enemy = nil }
            if clock - b.lastSeenTime > 4 { b.enemy = nil }
        }
        bots[i] = b
    }

    /// Updates the bot's state from what it knows.
    private func decide(_ i: Int) {
        var b = bots[i]
        if b.enemyVisible {
            b.state = .combat
            bots[i] = b
            maybeThrowGrenade(i)
            return
        }
        // Reload in cover.
        if let item = b.item, item.clip < item.weapon.spec.magazine / 3, item.reserve > 0, b.reloadTimer <= 0 {
            b.reloadTimer = item.weapon.spec.reloadTime
        }
        if b.state == .combat {
            b.state = .moving
            b.path = []
            b.goal = b.lastSeenPosition ?? b.goal
            if b.aggression < 0.35 && rng.unit() < 0.5 { b.goal = nil }
            if mode.hasBomb && !bomb.isPlanted {
                if b.hasBomb {
                    // The carrier never chases: the bomb goes to the site.
                    b.goal = siteCenter(b.targetSite)
                } else if b.team == .terrorist && b.aggression < 0.7 {
                    b.goal = siteCenter(b.targetSite) + Vec3(rng.range(-3, 3), 0, rng.range(-3, 3))
                } else if b.team == .counterTerrorist && b.aggression < 0.75 {
                    // Defenders go back to their angle instead of pushing out of the site.
                    b.goal = bombGoal(for: b, index: i)
                }
            }
            // On the hill the fight is for the zone: only the boldest chase.
            if mode == .kingOfTheHill && b.aggression < 0.85 { b.goal = hillGoal(for: b) }
            if mode == .captureTheFlag { b.goal = flagGoal(for: b, index: i) }
            if mode == .escort && (isVIP(.bot(i)) || b.aggression < 0.7) {
                b.goal = b.team == .terrorist ? escortGoal(for: b, index: i) : bombGoal(for: b, index: i)
            }
        }
        bots[i] = b
        // Objectives
        if mode.hasBomb { decideBomb(i) }
        if mode == .hostageRescue { decideHostage(i) }
        if mode == .captureTheFlag { decideFlag(i) }
        if mode == .survival { decideSurvival(i) }
        b = bots[i]
        if let f = b.followTarget, isAlive(f) {
            let fp = position(of: f)
            if simd_distance(fp, b.body.position) > 4 {
                if b.goal.map({ simd_distance($0, fp) > 3 }) ?? true { b.goal = fp; b.path = [] }
            } else {
                b.goal = nil
            }
            b.state = .following
        } else if b.followTarget != nil {
            b.followTarget = nil
        }
        if b.state == .holding {
            b.holdTimer -= 0.15
            if b.holdTimer <= 0 && !mode.hasSites { bots[i] = b; planBot(i); return }
        }
        if b.goal == nil && b.state == .moving && b.followTarget == nil {
            if mode.respawnsInMatch || (b.team == .terrorist && b.aggression > 0.5) {
                bots[i] = b
                planBot(i)
                return
            }
            b.state = .holding
            b.holdTimer = 8
            b.holdYaw = b.yaw
        }
        // Hearing: turn towards noise.
        if clock - b.heardTime < 1.5, let heard = b.heardPosition, b.state == .holding {
            b.holdYaw = atan2(heard.x - b.body.position.x, -(heard.z - b.body.position.z))
            // In bomb defusal defenders keep their site; only the boldest go to look.
            let guarding = (mode.hasSites && b.team == .counterTerrorist && !bomb.isPlanted) || (mode == .kingOfTheHill && isOnHill(b.body.position))
            let leave: Float = guarding ? 0.85 : 0.6
            if b.aggression > leave && !b.saving { b.goal = heard; b.path = []; b.state = .moving }
        }
        bots[i] = b
    }

    private func decideBomb(_ i: Int) {
        var b = bots[i]
        // Save: a lone attacker against three or more with too little time to plant falls back and keeps the gun.
        if b.team == .terrorist && !bomb.isPlanted && !b.saving && match.phase == .live
            && aliveCount(.terrorist) == 1 && aliveCount(.counterTerrorist) >= 3 && match.roundTimeLeft < 25
            && (b.primary.map { $0.weapon.spec.price >= 2000 } ?? false) {
            b.saving = true
            if b.hasBomb { bots[i] = b; dropBomb(from: b.body.position); b = bots[i] }
            let spawn = world.spawnsT.min { simd_distance($0.position, b.body.position) < simd_distance($1.position, b.body.position) }
            b.goal = spawn?.position
            b.path = []
            b.state = .moving
            botSay(i, .fallBack)
        }
        if b.saving {
            if b.goal == nil { b.state = .holding; b.holdTimer = 99 }
            bots[i] = b
            return
        }
        switch bomb {
        case .carried(let who) where who == .bot(i):
            if siteIndex(at: b.body.position) != nil && b.body.onGround {
                b.state = .planting
                b.goal = nil
            } else if b.goal == nil || b.state == .holding {
                b.goal = siteCenter(b.targetSite)
                b.path = []
                b.state = .moving
            }
        case .dropped(let p):
            if b.team == .terrorist && b.state != .seekingBomb {
                let nearest = bots.indices.filter { bots[$0].alive && bots[$0].team == .terrorist }
                    .min { simd_distance(bots[$0].body.position, p) < simd_distance(bots[$1].body.position, p) }
                if nearest == i {
                    b.goal = p
                    b.path = []
                    b.state = .seekingBomb
                }
            }
            if b.team == .terrorist && simd_distance(b.body.position, p) < 1.3 {
                bots[i] = b
                giveBomb(to: .bot(i))
                planBot(i)
                return
            }
        case .planted(_, let p):
            if b.team == .counterTerrorist {
                let distance = simd_distance(b.body.position, p)
                if distance < 1.6 {
                    let enemiesNear = bots.contains { $0.alive && $0.team == .terrorist && simd_distance($0.body.position, p) < 14 }
                        || (!dead && playerTeam == .terrorist && simd_distance(body.position, p) < 14)
                    // A careful bot clears the site before defusing, unless time runs out.
                    let needed = b.defuseKit ? MatchRules.defuseKitTime : MatchRules.defuseTime
                    if !enemiesNear || bombTimeLeft < needed + 1.5 {
                        b.state = .defusing
                        b.goal = nil
                    }
                } else if b.state != .defusing && (b.goal.map { simd_distance($0, p) > 2 } ?? true) {
                    b.goal = p
                    b.path = []
                    b.state = .moving
                    b.followTarget = nil
                }
                // Save the gear when the defuse cannot be made in time.
                let travel = distance / 5
                if bombTimeLeft < travel + (b.defuseKit ? 5 : 10) - 1 && distance > 6 && b.state != .defusing {
                    b.goal = nil
                    b.state = .holding
                    b.holdTimer = 99
                }
            } else if b.state != .holding && b.goal == nil {
                b.holdPoint = b.body.position
                b.state = .holding
                b.holdTimer = 99
            }
        default:
            break
        }
        if b.team == .counterTerrorist, b.state == .moving, b.goal == nil, !bomb.isPlanted {
            b.state = .holding
            b.holdTimer = 99
            let spots = world.holdSpots.indices.contains(b.targetSite) ? world.holdSpots[b.targetSite] : []
            if let s = spots.first(where: { simd_distance($0.position, b.body.position) < 2.5 }) { b.holdYaw = s.yaw }
        }
        // Attackers wait a little before the push, then go together.
        if b.team == .terrorist && !b.hasBomb && b.state == .holding && match.roundTimeLeft < MatchRules.roundTime - 25 && !bomb.isPlanted {
            b.goal = siteCenter(b.targetSite) + Vec3(rng.range(-3, 3), 0, rng.range(-3, 3))
            b.path = []
            b.state = .moving
        }
        bots[i] = b
    }

    private func decideHostage(_ i: Int) {
        var b = bots[i]
        guard b.team == .counterTerrorist else { bots[i] = b; return }
        if let h = b.escortHostage {
            if !hostages.indices.contains(h) || !hostages[h].alive || hostages[h].rescued || hostages[h].leader != .bot(i) {
                b.escortHostage = nil
                bots[i] = b
                planBot(i)
                return
            }
        } else if let h = hostages.indices.first(where: { hostages[$0].alive && !hostages[$0].rescued && hostages[$0].leader == nil
            && simd_distance(hostages[$0].body.position, b.body.position) < 1.9 }) {
            hostages[h].leader = .bot(i)
            b.escortHostage = h
            bots[i] = b
            planBot(i)
            botSay(i, .followMe)
            return
        }
        bots[i] = b
    }

    // MARK: Acting

    private func act(_ i: Int, dt: Float) {
        var b = bots[i]
        var lookYaw = b.yaw
        var lookPitch: Float = 0
        var moveDirection = Vec2.zero
        var jump = false
        var crouch = false
        var walk = false
        var wantFire = false

        switch b.state {
        case .combat:
            if let e = b.enemy, isAlive(e) {
                let target = aimPoint(for: e, bot: b)
                let d = target - b.eye
                lookYaw = atan2(d.x, -d.z) + b.aimOffset.x
                lookPitch = atan2(d.y, simd_length(Vec2(d.x, d.z))) + b.aimOffset.y
                b.aimOffset *= max(0, 1 - dt * (2 + b.skill.turnSpeed * 0.4))
                b.reactionTimer -= dt
                let distance = simd_length(d)
                // Strafe while fighting, counter-strafe before the shot when skilled.
                b.strafeTimer -= dt
                if b.strafeTimer <= 0 {
                    b.strafeTimer = rng.range(0.35, 0.9)
                    b.strafeDirection = -b.strafeDirection
                    b.crouching = !b.difficulty.isLow && rng.unit() < 0.25 && distance > 12
                }
                let right = MathX.right(yaw: lookYaw)
                let still = b.skill.recoilControl > 0.6 && b.fireCooldown < 0.05
                if !still || b.weapon.spec.category == .smg || b.weapon.spec.category == .pistol {
                    moveDirection = Vec2(right.x, right.z) * b.strafeDirection
                }
                if b.aggression > 0.7 && distance > 10 {
                    let f = MathX.forward(yaw: lookYaw, pitch: 0)
                    moveDirection += Vec2(f.x, f.z) * 0.6
                }
                if b.weapon == .knife {
                    let f = MathX.forward(yaw: lookYaw, pitch: 0)
                    moveDirection = Vec2(f.x, f.z)
                }
                // With the flag in reach or in hand, keep running for it while shooting.
                if mode == .captureTheFlag, let goal = b.goal, carriesFlag(.bot(i)) || simd_distance(goal, b.body.position) < 16 {
                    if b.path.isEmpty { b.path = nav?.path(from: b.body.position, to: goal) ?? [goal]; b.pathIndex = 0 }
                    let wp = b.pathIndex < b.path.count ? b.path[b.pathIndex] : goal
                    let flat = Vec2(wp.x - b.body.position.x, wp.z - b.body.position.z)
                    if simd_length(flat) < 0.45 && b.pathIndex < b.path.count { b.pathIndex += 1 }
                    if simd_length(flat) > 0.05 { moveDirection = simd_normalize(flat) + moveDirection * 0.25 }
                    jump = wp.y - b.body.position.y > 0.55
                    crouch = false
                    b.crouching = false
                }
                crouch = b.crouching
                let aimed = angleDifference(b.yaw, lookYaw) < 0.08 + 1 / max(distance, 1)
                wantFire = b.reactionTimer <= 0 && aimed && b.enemyVisible
                if b.weapon == .knife { wantFire = wantFire && distance < 1.8 }
                if b.weapon.spec.category == .sniper || b.weapon == .deagle { walk = true; moveDirection *= 0.3 }
            } else {
                b.state = .moving
            }
        case .planting, .defusing:
            crouch = b.state == .defusing
            b.actionProgress += dt
            let needed = b.state == .planting ? MatchRules.plantTime : (b.defuseKit ? MatchRules.defuseKitTime : MatchRules.defuseTime)
            if b.actionProgress >= needed {
                b.actionProgress = 0
                let state = b.state
                b.state = .holding
                b.holdTimer = 99
                bots[i] = b
                if state == .planting {
                    plantBomb(by: .bot(i), at: b.body.position)
                    botSay(i, .inPosition)
                } else {
                    defuseBomb(by: .bot(i))
                }
                return
            }
            if b.state == .planting, !b.hasBomb { b.state = .moving; b.actionProgress = 0 }
            if b.state == .defusing, !bomb.isPlanted { b.state = .holding; b.actionProgress = 0 }
        case .holding:
            b.actionProgress = 0
            b.lookAround -= dt
            if b.lookAround <= 0 {
                b.lookAround = rng.range(1.2, 3)
                b.holdYaw += rng.range(-0.8, 0.8)
            }
            lookYaw = MathX.damp(b.yaw, b.holdYaw, rate: 3, dt: dt)
            if let hp = b.holdPoint, simd_distance(Vec2(hp.x, hp.z), Vec2(b.body.position.x, b.body.position.z)) > 1 {
                moveDirection = simd_normalize(Vec2(hp.x - b.body.position.x, hp.z - b.body.position.z))
                walk = true
            }
        case .moving, .seekingBomb, .following, .escorting, .buying:
            b.actionProgress = 0
            if b.state == .buying { b.state = .moving }
            if let goal = b.goal {
                b.repathTimer -= dt
                if b.path.isEmpty || b.repathTimer <= 0 && b.state == .following {
                    b.path = nav?.path(from: b.body.position, to: goal) ?? [goal]
                    b.pathIndex = 0
                    b.repathTimer = 1.2
                }
                if b.pathIndex < b.path.count {
                    let wp = b.path[b.pathIndex]
                    let flat = Vec2(wp.x - b.body.position.x, wp.z - b.body.position.z)
                    let len = simd_length(flat)
                    if len < 0.45 && abs(wp.y - b.body.position.y) < 1.2 {
                        b.pathIndex += 1
                    } else {
                        moveDirection = len > 0.001 ? flat / len : .zero
                        jump = wp.y - b.body.position.y > 0.55 && !b.body.climbing
                        lookYaw = atan2(flat.x, -flat.y)
                        if b.body.climbing { lookYaw = b.yaw }
                    }
                } else {
                    b.goal = nil
                    b.path = []
                }
                // Recently heard or saw someone: look that way while moving.
                if let last = b.lastSeenPosition, clock - b.lastSeenTime < 3 {
                    lookYaw = atan2(last.x - b.body.position.x, -(last.z - b.body.position.z))
                }
                walk = b.aggression < 0.3 && !mode.respawnsInMatch && (b.goal.map { simd_distance($0, b.body.position) < 12 } ?? false)
                // Stuck: jump, then find another way.
                b.stuckTimer += dt
                if b.stuckTimer > 0.8 {
                    if simd_distance(b.lastProgress, b.body.position) < 0.4 && moveDirection != .zero {
                        jump = true
                        if b.stuckTimer > 2.5 { b.path = []; b.stuckTimer = 0; b.goal = b.goal.map { $0 + Vec3(rng.range(-2, 2), 0, rng.range(-2, 2)) } }
                    } else {
                        b.stuckTimer = 0
                        b.lastProgress = b.body.position
                    }
                }
            }
        case .dead:
            break
        }

        // Standing in fire: step out of it, away from its middle, unless busy with the bomb.
        if b.actionProgress <= 0, let fire = fire(at: b.body.position) {
            var away = Vec2(b.body.position.x - fire.center.x, b.body.position.z - fire.center.z)
            if simd_length(away) < 0.1 { away = Vec2(cos(b.yaw), sin(b.yaw)) }
            moveDirection = simd_normalize(away)
            walk = false
            if b.state != .combat { lookYaw = atan2(moveDirection.x, -moveDirection.y) }
        }

        // Turn towards the look direction at the bot's turn speed.
        let turn = b.skill.turnSpeed * dt * (b.state == .combat ? 1.4 : 1)
        b.yaw += MathX.clamp(wrapAngle(lookYaw - b.yaw), -turn, turn)
        b.pitch = MathX.damp(b.pitch, lookPitch, rate: 8, dt: dt)

        // Relative movement: the body moves in the wanted direction whatever the bot looks at.
        var intent = MoveIntent(yaw: b.yaw)
        if moveDirection != .zero {
            let f = MathX.forward(yaw: b.yaw, pitch: 0)
            let r = MathX.right(yaw: b.yaw)
            intent.forward = simd_dot(moveDirection, Vec2(f.x, f.z))
            intent.strafe = simd_dot(moveDirection, Vec2(r.x, r.z))
        }
        if b.body.climbing && moveDirection != .zero { intent.forward = 1 }
        intent.jump = jump
        intent.crouch = crouch
        intent.walk = walk
        let maxSpeed = b.state == .planting || b.state == .defusing ? 0 : b.weapon.spec.speed
        let events = b.body.step(intent: intent, maxSpeed: maxSpeed, dt: dt, world: world)
        if b.body.onGround && b.body.horizontalSpeed > 3.3 && !walk && !crouch {
            b.stepDistance += events.stepDistance
            if b.stepDistance > 2.2 {
                b.stepDistance = 0
                let below = world.block(Int(floor(b.body.position.x)), Int(floor(b.body.position.y - 0.1)), Int(floor(b.body.position.z)))
                bots[i] = b
                movementSound(footstepSound(for: below), at: b.body.position, volume: 0.85, from: .bot(i))
                b = bots[i]
            }
        }
        bots[i] = b
        if events.jumped { movementSound(.jump, at: b.body.position, volume: 0.65, from: .bot(i)) }
        if events.landed && events.landingSpeed > 5 {
            movementSound(.land, at: b.body.position, volume: min(1, events.landingSpeed / 14), from: .bot(i))
        }
        b = bots[i]
        if events.landed && events.landingSpeed > 13 {
            bots[i] = b
            damageBot(i, zone: .legs, amount: (events.landingSpeed - 13) * 9 / HitZone.legs.multiplier, weapon: .knife, attacker: nil,
                      direction: Vec3(0, -1, 0), point: b.body.position, wallbang: false, explosive: true)
            b = bots[i]
            guard b.alive else { return }
        }
        bots[i] = b
        if b.state == .moving && mode.hasSites { botUtilityOnRoute(i) }
        if wantFire { botFire(i) }
        else if b.state == .combat, let item = b.item, item.clip == 0, item.reserve > 0, b.reloadTimer <= 0 {
            bots[i].reloadTimer = item.weapon.spec.reloadTime
        }
        // Out of ammo: change to the pistol, then the knife.
        if let item = bots[i].item, item.clip == 0 && item.reserve == 0 {
            bots[i].slot = bots[i].slot == 1 && bots[i].pistol != nil ? 2 : 3
            bots[i].drawTimer = 0.6
        } else if bots[i].item == nil && bots[i].slot != 3 && bots[i].slot != 4 {
            bots[i].slot = bots[i].primary != nil ? 1 : (bots[i].pistol != nil ? 2 : 3)
        }
    }

    private func aimPoint(for e: Combatant, bot b: Bot) -> Vec3 {
        let pos = position(of: e)
        let crouch: Float
        switch e {
        case .player: crouch = body.crouchBlend
        case .bot(let j): crouch = bots[j].body.crouchBlend
        }
        let k = 1 - crouch * 0.3
        let head = Hash.unit(b.id, match.round, Int(clock / 2), seed: 7) < b.skill.headshotBias
        return pos + Vec3(0, (head ? 1.62 : 1.2) * k, 0)
    }

    private func botFire(_ i: Int) {
        var b = bots[i]
        guard b.fireCooldown <= 0, b.drawTimer <= 0, b.reloadTimer <= 0 else { return }
        let weapon = b.weapon
        let spec = weapon.spec
        if spec.category == .knife {
            b.fireCooldown = 0.6
            bots[i] = b
            if let e = b.enemy, simd_distance(position(of: e), b.body.position) < 1.9 {
                switch e {
                case .player:
                    damagePlayer(armor > 0 ? 25 : 34, from: b.eye, attacker: .bot(i), weapon: .knife)
                case .bot(let j):
                    damageBot(j, zone: .chest, amount: 34, weapon: .knife, attacker: .bot(i), direction: b.forward, point: bots[j].body.position + Vec3(0, 1.2, 0), wallbang: false)
                }
                audio.play(.knifeHit, at: b.body.position, volume: 0.7)
            }
            return
        }
        guard var item = b.item, item.clip > 0 else {
            if let item = b.item, item.reserve > 0 { b.reloadTimer = spec.reloadTime }
            bots[i] = b
            return
        }
        // Semi-automatic weapons and long sprays are paced by skill.
        if !spec.automatic && b.timeSinceShot < spec.fireInterval + 0.12 * (1.2 - b.skill.recoilControl) { return }
        if spec.automatic && b.recoilShots > 4 + b.skill.recoilControl * 10 {
            if b.timeSinceShot < 0.25 { bots[i] = b; return }
            b.recoilShots = 0
        }
        item.clip -= 1
        b.item = item
        b.fireCooldown = spec.fireInterval
        b.timeSinceShot = 0
        let speedFraction = min(1, b.body.horizontalSpeed / max(spec.speed, 0.1))
        var spread = spec.spreadBase + spec.spreadMove * max(0, speedFraction - 0.3) / 0.7
        if !b.body.onGround { spread += spec.spreadAir }
        spread += spec.spreadFire * min(b.recoilShots, 10) * (1 - b.skill.recoilControl * 0.7)
        if spec.category == .sniper { spread = speedFraction < 0.2 ? spec.spreadBase : 0.05 }
        spread += b.skill.aimError * 0.35
        let recoil = spec.recoil(after: b.recoilShots) * (1 - b.skill.recoilControl)
        b.recoilShots += 1
        b.muzzleFlash = 1
        bots[i] = b
        let eye = b.eye
        for _ in 0..<spec.pellets {
            let a = rng.unit() * 2 * .pi
            let r = rng.unit().squareRoot() * spread
            let dir = MathX.forward(yaw: b.yaw + recoil.x + cos(a) * r, pitch: b.pitch + recoil.y + sin(a) * r)
            let muzzle = eye + MathX.forward(yaw: b.yaw, pitch: b.pitch) * 0.7 + MathX.right(yaw: b.yaw) * 0.15 - Vec3(0, 0.2, 0)
            fireBullet(origin: eye, direction: dir, spec: spec, tracer: spec.pellets == 1 || rng.unit() < 0.3, shooter: .bot(i), muzzle: muzzle)
        }
        let distance = simd_distance(eye, body.eyePosition)
        if distance < 90 {
            let silenced = item.silenced || spec.sound == .silenced
            audio.play(silenced ? .silenced : spec.sound, at: eye, volume: max(0.15, 1 - distance / 90) * 0.85)
        }
        noise(at: eye, radius: 45, from: .bot(i))
    }

    private func maybeThrowGrenade(_ i: Int) {
        var b = bots[i]
        guard b.grenadeCooldown <= 0, let e = b.enemy else { return }
        let target = position(of: e)
        let distance = simd_distance(target, b.body.position)
        guard distance > 7 && distance < 28, rng.unit() < b.skill.grenadeChance * 0.25 else { b.grenadeCooldown = 1; bots[i] = b; return }
        // Fire on an enemy who holds still behind cover, otherwise an HE or a flash.
        let v = velocity(of: e)
        let still = simd_length(Vec2(v.x, v.z)) < 1
        let kind: WeaponID? = still && (b.grenades[.incendiary] ?? 0) > 0 ? .incendiary
            : [WeaponID.heGrenade, .flashbang, .incendiary].first { (b.grenades[$0] ?? 0) > 0 }
        guard let kind else { return }
        b.grenades[kind, default: 1] -= 1
        if (b.grenades[kind] ?? 0) <= 0 { b.grenades[kind] = nil }
        b.grenadeCooldown = 6
        bots[i] = b
        botThrow(i, kind: kind, at: target)
    }

    /// Throws a grenade on a high arc so it lands near a point.
    func botThrow(_ i: Int, kind: WeaponID, at target: Vec3) {
        let b = bots[i]
        let origin = b.eye + MathX.forward(yaw: b.yaw, pitch: 0) * 0.4
        let flat = Vec2(target.x - origin.x, target.z - origin.z)
        let distance = max(1, simd_length(flat))
        let t = MathX.clamp(distance / 14, 0.5, 1.6)
        let vy = (target.y - origin.y + 0.5 * 18 * t * t) / t
        let horizontal = flat / t
        let velocity = Vec3(horizontal.x, vy, horizontal.y)
        var g = GrenadeProjectile(kind: kind, position: origin, velocity: velocity, fuse: GrenadeProjectile.fuse(for: kind),
                                  spin: Vec3(rng.range(-8, 8), rng.range(-8, 8), 0))
        g.owner = .bot(i)
        projectiles.append(g)
        if simd_distance(origin, body.position) < 25 { audio.play(.knifeSwing, at: origin, volume: 0.4) }
        if !hostile(.bot(i), .player) && b.skill.talks { addChat(L10n.string("radio.grenadeOut"), sender: b.name, team: b.team) }
    }

    /// Smoke grenades thrown at the map's known spots on the way to a site, and a flash or an HE
    /// into the site just before the team goes in (attackers before the plant, defenders on the retake).
    func botUtilityOnRoute(_ i: Int) {
        botEntryUtility(i)
        let b = bots[i]
        guard (b.grenades[.smokeGrenade] ?? 0) > 0, b.grenadeCooldown <= 0 else { return }
        for spot in world.grenadeSpots where spot.team == b.team && spot.kind == .smokeGrenade && simd_distance(spot.from, b.body.position) < spot.radius {
            bots[i].grenades[.smokeGrenade] = nil
            bots[i].grenadeCooldown = 8
            botThrow(i, kind: .smokeGrenade, at: spot.target)
            return
        }
    }
}

extension GameSession {
    /// Where a bot's team is pushing: the planted bomb for defenders, the target site for attackers.
    private func entryObjective(for b: Bot) -> Vec3? {
        if mode == .escort { return b.team == .terrorist ? siteCenterPoint(b.targetSite) : nil }
        switch bomb {
        case .planted(_, let p): return b.team == .counterTerrorist ? p : nil
        case .carried, .dropped: return b.team == .terrorist ? siteCenterPoint(b.targetSite) : nil
        default: return nil
        }
    }

    private func siteCenterPoint(_ s: Int) -> Vec3? { world.sites.indices.contains(s) ? world.sites[s].center : nil }

    func botEntryUtility(_ i: Int) {
        let b = bots[i]
        guard b.grenadeCooldown <= 0, b.difficulty != .beginner, rng.unit() < 0.3 + b.skill.grenadeChance * 0.7 else { return }
        let kind: WeaponID
        if (b.grenades[.flashbang] ?? 0) > 0 { kind = .flashbang } else if (b.grenades[.heGrenade] ?? 0) > 0 { kind = .heGrenade } else { return }
        guard let target = entryObjective(for: b) else { return }
        if let last = entryUtilityClock[b.team], clock - last < 5 { return }
        let distance = simd_distance(b.body.position, target)
        guard distance > 9 && distance < 22 else { return }
        // Only over open ground: the arc needs the way to the site to be clear.
        let aim = target + Vec3(0, 1.5, 0)
        let blocked = VoxelRaycast.first(origin: b.eye, direction: aim - b.eye, maxDistance: simd_distance(aim, b.eye)) { x, y, z in self.world.isSolid(x, y, z) }
        guard blocked == nil else { return }
        // Throw only when a teammate is close enough to follow it in.
        let support = bots.indices.contains { j in j != i && bots[j].alive && bots[j].team == b.team && simd_distance(bots[j].body.position, b.body.position) < 9 }
            || (!dead && playerTeam == b.team && simd_distance(body.position, b.body.position) < 9)
        guard support else { return }
        bots[i].grenades[kind, default: 1] -= 1
        if (bots[i].grenades[kind] ?? 0) <= 0 { bots[i].grenades[kind] = nil }
        bots[i].grenadeCooldown = 6
        entryUtilityClock[b.team] = clock
        botThrow(i, kind: kind, at: target + Vec3(0, 0.5, 0))
    }
}

func wrapAngle(_ a: Float) -> Float {
    var x = a.truncatingRemainder(dividingBy: 2 * .pi)
    if x > .pi { x -= 2 * .pi }
    if x < -.pi { x += 2 * .pi }
    return x
}

func angleDifference(_ a: Float, _ b: Float) -> Float { abs(wrapAngle(a - b)) }
