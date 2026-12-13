//
//  NetSync.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import simd

/// Network play. The host runs the whole match and treats each remote player as a soldier driven by
/// that player's controls. Clients move their own soldier at once (prediction), send their controls,
/// and draw everyone else from the host's snapshots, smoothed between updates.
extension GameSession {
    var isNetHost: Bool { config.network == .host }
    var isNetClient: Bool { config.network == .client }

    static let snapshotInterval: Float = 1 / 20
    static let inputInterval: Float = 1 / 30

    // MARK: Setup

    func setupNetwork() {
        guard let role = config.network else { return }
        let service = NetworkService.shared
        service.onMessage = { [weak self] message, id in self?.receive(message, from: id) }
        if role == .host {
            assignRemotePlayers()
            service.onPlayerLeft = { [weak self] id in self?.remotePlayerLeft(id) }
            service.onSpectator = { [weak self] name in
                guard let self else { return }
                let text = L10n.format("chat.spectatorJoined", name)
                self.addChat(text, sender: nil, team: self.playerTeam)
                self.netEvent(.chat(sender: nil, text: text, team: self.playerTeam))
            }
        }
    }

    /// A guest who leaves hands their soldier to a bot, instead of it repeating their last controls.
    func remotePlayerLeft(_ id: String) {
        guard let i = bots.firstIndex(where: { $0.remotePeer == id }) else { return }
        bots[i].remotePeer = nil
        remoteInputs[i] = nil
        remotePressed[i] = nil
    }

    /// Gives each remote player a soldier of the team they picked, replacing a bot.
    private func assignRemotePlayers() {
        let service = NetworkService.shared
        for var player in service.lobby.players where player.id != service.myID {
            // The session sets the network up after the match does; a player already given a soldier keeps that one.
            if bots.contains(where: { $0.remotePeer == player.id }) { continue }
            // Survival is played together: every guest joins the host's squad.
            if mode.squadOnly { player.team = playerTeam }
            if let i = bots.indices.first(where: { bots[$0].team == player.team && bots[$0].remotePeer == nil }) {
                bots[i].remotePeer = player.id
                bots[i].name = player.name
            } else {
                var bot = Bot(id: bots.count, name: player.name, team: player.team, difficulty: config.difficulty, rng: &rng)
                bot.remotePeer = player.id
                bot.money = mode.usesEconomy ? MatchRules.startMoney : 16000
                bots.append(bot)
                let list = player.team == .terrorist ? world.spawnsT : world.spawnsCT
                if let spot = list.last { bots[bots.count - 1].respawn(at: spot, keepGear: false) }
            }
        }
    }

    // MARK: Receiving

    func receive(_ message: NetMessage, from id: String) {
        switch message {
        case .input(let input) where isNetHost:
            guard let i = bots.firstIndex(where: { $0.remotePeer == id }) else { return }
            if let last = remoteInputs[i], last.sequence > input.sequence && last.sequence - input.sequence < 1000 { return }
            let pressed = Set(input.pressed)
            remotePressed[i, default: []].formUnion(pressed)
            remoteInputs[i] = input
        case .buyWeapon(let raw) where isNetHost:
            if let i = bots.firstIndex(where: { $0.remotePeer == id }), let w = WeaponID(rawValue: raw) { remoteBuy(i, weapon: w) }
        case .buyEquipment(let raw) where isNetHost:
            if let i = bots.firstIndex(where: { $0.remotePeer == id }), let e = Equipment(rawValue: raw) { remoteBuy(i, equipment: e) }
        case .radio(let raw) where isNetHost:
            if let i = bots.firstIndex(where: { $0.remotePeer == id }), let m = RadioMessage(rawValue: raw) {
                addChat(L10n.string(m.textKey), sender: bots[i].name, team: bots[i].team)
            }
        case .ping(let sent):
            NetworkService.shared.send(.pong(sent), to: id, reliable: false)
        case .pong(let sent):
            peerPing[id] = Int(((Date().timeIntervalSince1970 - sent) * 1000).rounded())
        case .snapshot(let s) where isNetClient:
            apply(s)
        case .event(let e) where isNetClient:
            apply(e)
        default:
            break
        }
    }

    // MARK: Host

    /// Moves and fires a soldier from its player's controls.
    func applyRemote(_ i: Int, dt: Float) {
        guard let input = remoteInputs[i] else {
            _ = bots[i].body.step(intent: MoveIntent(yaw: bots[i].yaw), maxSpeed: 0, dt: dt, world: world)
            return
        }
        let held = Set(input.held.compactMap(GameAction.init(rawValue:)))
        let pressed = Set((remotePressed[i] ?? []).compactMap(GameAction.init(rawValue:)))
        remotePressed[i] = []
        var b = bots[i]
        b.yaw = input.yaw
        b.pitch = input.pitch
        let busy = b.actionProgress > 0
        let canMove = !frozen && !busy
        let intent = MoveIntent(forward: canMove ? input.moveY : 0, strafe: canMove ? input.moveX : 0, jump: canMove && held.contains(.jump),
                                crouch: held.contains(.crouch), walk: held.contains(.walk), yaw: b.yaw)
        let events = b.body.step(intent: intent, maxSpeed: b.weapon.spec.speed, dt: dt, world: world)
        if pressed.contains(.slot1), b.primary != nil { b.slot = 1; b.drawTimer = 0.5 }
        if pressed.contains(.slot2), b.pistol != nil { b.slot = 2; b.drawTimer = 0.5 }
        if pressed.contains(.slot3) { b.slot = 3; b.drawTimer = 0.4 }
        if pressed.contains(.nextWeapon) || pressed.contains(.previousWeapon) || pressed.contains(.lastWeapon) {
            let order = [1, 2, 3].filter { $0 == 3 || ($0 == 1 && b.primary != nil) || ($0 == 2 && b.pistol != nil) }
            if let k = order.firstIndex(of: b.slot) { b.slot = order[(k + 1) % order.count]; b.drawTimer = 0.5 }
        }
        if pressed.contains(.reload), let item = b.item, item.clip < item.weapon.spec.magazine, item.reserve > 0, b.reloadTimer <= 0 {
            b.reloadTimer = item.weapon.spec.reloadTime
        }
        if pressed.contains(.slot4), let g = WeaponID.grenadeOrder.first(where: { (b.grenades[$0] ?? 0) > 0 }) {
            b.grenades[g, default: 1] -= 1
            if (b.grenades[g] ?? 0) <= 0 { b.grenades[g] = nil }
            bots[i] = b
            let target = b.eye + MathX.forward(yaw: b.yaw, pitch: b.pitch) * 16
            botThrow(i, kind: g, at: target)
            b = bots[i]
        }
        if b.body.onGround && b.body.horizontalSpeed > 3.3 && !intent.walk && !intent.crouch {
            b.stepDistance += events.stepDistance
            if b.stepDistance > 2.2 {
                b.stepDistance = 0
                bots[i] = b
                let below = world.block(Int(floor(b.body.position.x)), Int(floor(b.body.position.y - 0.1)), Int(floor(b.body.position.z)))
                movementSound(footstepSound(for: below), at: b.body.position, volume: 0.85, from: .bot(i))
                b = bots[i]
            }
        }
        bots[i] = b
        if events.jumped { movementSound(.jump, at: b.body.position, volume: 0.65, from: .bot(i)) }
        if events.landed && events.landingSpeed > 5 {
            movementSound(.land, at: b.body.position, volume: min(1, events.landingSpeed / 14), from: .bot(i))
        }
        if events.landed && events.landingSpeed > 13 {
            damageBot(i, zone: .legs, amount: (events.landingSpeed - 13) * 9 / HitZone.legs.multiplier,
                      weapon: .knife, attacker: nil, direction: Vec3(0, -1, 0), point: b.body.position, wallbang: false, explosive: true)
        }
        b = bots[i]
        guard b.alive else { return }
        // Plant and defuse.
        let use = held.contains(.use)
        if isRoundBased && match.phase == .live && use && b.hasBomb && siteIndex(at: b.body.position) != nil && b.body.onGround {
            b.actionProgress += dt
            if b.actionProgress >= MatchRules.plantTime {
                b.actionProgress = 0
                bots[i] = b
                plantBomb(by: .bot(i), at: b.body.position)
                return
            }
        } else if isRoundBased, use, b.team == .counterTerrorist, case .planted(_, let p) = bomb, simd_distance(p, b.body.position) < 1.8 {
            b.actionProgress += dt
            if b.actionProgress >= (b.defuseKit ? MatchRules.defuseKitTime : MatchRules.defuseTime) {
                b.actionProgress = 0
                bots[i] = b
                defuseBomb(by: .bot(i))
                return
            }
        } else {
            b.actionProgress = 0
        }
        if pressed.contains(.use), b.team == .counterTerrorist,
           let h = hostages.indices.first(where: { hostages[$0].alive && !hostages[$0].rescued && simd_distance(hostages[$0].body.position, b.body.position) < 2 }) {
            hostages[h].leader = hostages[h].leader == .bot(i) ? nil : .bot(i)
        }
        if case .dropped(let p) = bomb, b.team == .terrorist, simd_distance(p, b.body.position) < 1.2 {
            bots[i] = b
            giveBomb(to: .bot(i))
            b = bots[i]
        }
        bots[i] = b
        if held.contains(.fire) && !frozen && b.actionProgress == 0 { remoteFire(i, firstShot: pressed.contains(.fire)) }
    }

    /// Fires a remote player's weapon where they aim, with the same spread rules as the local player.
    private func remoteFire(_ i: Int, firstShot: Bool) {
        var b = bots[i]
        guard b.fireCooldown <= 0, b.drawTimer <= 0, b.reloadTimer <= 0 else { return }
        let spec = b.weapon.spec
        if !spec.automatic && !firstShot { return }
        if spec.category == .knife {
            b.fireCooldown = spec.fireInterval
            bots[i] = b
            let dir = MathX.forward(yaw: b.yaw, pitch: b.pitch)
            // Same rules as every other weapon: free for all and friendly fire included.
            for (j, o) in bots.enumerated() where o.alive && j != i && canHurt(.bot(i), .bot(j)) {
                if let hit = SoldierShape.intersect(position: o.body.position, yaw: o.yaw, crouch: o.body.crouchBlend, origin: b.eye, direction: dir), hit.distance < 1.8 {
                    damageBot(j, zone: .chest, amount: 40 * hurtScale(.bot(i), .bot(j)), weapon: .knife, attacker: .bot(i), direction: dir, point: b.eye + dir * hit.distance, wallbang: false)
                    return
                }
            }
            if !dead && canHurt(.bot(i), .player),
               let hit = SoldierShape.intersect(position: body.position, yaw: yaw, crouch: body.crouchBlend, origin: b.eye, direction: dir), hit.distance < 1.8 {
                damagePlayer((armor > 0 ? 30 : 40) * hurtScale(.bot(i), .player), from: b.eye, attacker: .bot(i), weapon: .knife)
            }
            return
        }
        guard var item = b.item, item.clip > 0 else {
            if let item = b.item, item.reserve > 0 { b.reloadTimer = spec.reloadTime }
            bots[i] = b
            return
        }
        item.clip -= 1
        b.item = item
        b.fireCooldown = spec.fireInterval
        b.timeSinceShot = 0
        let speedFraction = min(1, b.body.horizontalSpeed / max(spec.speed, 0.1))
        var spread = spec.spreadBase + spec.spreadMove * max(0, speedFraction - 0.3) / 0.7
        if !b.body.onGround { spread += spec.spreadAir }
        spread += spec.spreadFire * min(b.recoilShots, 10)
        if b.body.crouched { spread *= spec.crouchFactor }
        let recoil = spec.recoil(after: b.recoilShots)
        b.recoilShots += 1
        b.muzzleFlash = 1
        b.burstLeft &+= 1
        bots[i] = b
        let eye = b.eye
        for _ in 0..<spec.pellets {
            let a = rng.unit() * 2 * .pi
            let r = rng.unit().squareRoot() * spread
            let dir = MathX.forward(yaw: b.yaw + recoil.x + cos(a) * r, pitch: b.pitch + recoil.y + sin(a) * r)
            fireBullet(origin: eye, direction: dir, spec: spec, tracer: true, shooter: .bot(i), muzzle: eye + dir * 0.7 - Vec3(0, 0.2, 0))
        }
        let d = simd_distance(eye, body.eyePosition)
        if d < 90 { audio.play(item.silenced ? .silenced : spec.sound, at: eye, volume: max(0.15, 1 - d / 90) * 0.85) }
        noise(at: eye, radius: 45, from: .bot(i))
    }

    private func remoteCanBuy(_ b: Bot) -> Bool {
        guard b.alive, !matchOver else { return false }
        switch mode {
        case .freeTraining, .teamDeathmatch, .kingOfTheHill, .captureTheFlag, .freeForAll: return true
        case .survival: return waveBreak > 0
        case .aimLab, .armsRace: return false
        case .bombDefusal, .hostageRescue, .escort, .wingman:
            guard match.buyTimeLeft > 0, match.phase == .freeze || match.phase == .live else { return false }
            let spawns = b.team == .terrorist ? world.spawnsT : world.spawnsCT
            return spawns.contains { simd_distance(Vec2($0.position.x, $0.position.z), Vec2(b.body.position.x, b.body.position.z)) < 11 }
        }
    }

    private func remoteBuy(_ i: Int, weapon: WeaponID) {
        var b = bots[i]
        let spec = weapon.spec
        guard remoteCanBuy(b), b.money >= spec.price || !mode.usesEconomy else { return }
        guard spec.team == .both || (spec.team == .terrorist) == (b.team == .terrorist) else { return }
        guard vipMayBuy(weapon, by: .bot(i)) else { return }
        switch spec.category {
        case .grenade:
            guard (b.grenades[weapon] ?? 0) < weapon.grenadeCap,
                  b.grenades.values.reduce(0, +) < MatchRules.maxGrenades else { return }
            b.grenades[weapon, default: 0] += 1
        case .pistol: b.pistol = InventoryItem(weapon); b.slot = 2
        case .knife, .objective: return
        default: b.primary = InventoryItem(weapon); b.slot = 1
        }
        if mode.usesEconomy { b.money -= spec.price }
        b.drawTimer = 0.6
        bots[i] = b
    }

    private func remoteBuy(_ i: Int, equipment: Equipment) {
        var b = bots[i]
        guard remoteCanBuy(b), b.money >= equipment.price || !mode.usesEconomy else { return }
        switch equipment {
        case .kevlar:
            guard b.armor < 100 else { return }
            b.armor = 100
        case .kevlarHelmet:
            guard b.armor < 100 || !b.helmet else { return }
            b.armor = 100; b.helmet = true
        case .defuseKit:
            guard b.team == .counterTerrorist, !b.defuseKit else { return }
            b.defuseKit = true
        case .nightVision:
            guard !b.hasNightVision else { return }
            b.hasNightVision = true
        }
        if mode.usesEconomy { b.money -= equipment.price }
        bots[i] = b
    }

    /// Measures the round trip once a second.
    func sendPings(_ dt: Float) {
        pingAccumulator += dt
        guard pingAccumulator >= 1 else { return }
        pingAccumulator = 0
        NetworkService.shared.broadcast(.ping(Date().timeIntervalSince1970), reliable: false)
    }

    /// Sends each remote player the match as seen from their soldier.
    func hostBroadcast(_ dt: Float) {
        sendPings(dt)
        snapshotAccumulator += dt
        guard snapshotAccumulator >= Self.snapshotInterval else { return }
        snapshotAccumulator = 0
        netTick &+= 1
        var soldiers: [NetSoldier] = [NetSoldier(id: -1, name: settings.playerName, team: playerTeam, x: body.position.x, y: body.position.y, z: body.position.z,
                                                 vx: body.velocity.x, vy: body.velocity.y, vz: body.velocity.z, yaw: yaw, pitch: pitch,
                                                 crouch: body.crouchBlend, alive: !dead, weapon: activeWeapon.rawValue, shots: hostShots,
                                                 helmet: helmet, armor: armor > 0, bomb: hasBomb, kills: playerLine.kills, deaths: playerLine.deaths,
                                                 assists: playerLine.assists, score: playerLine.score, mvps: playerLine.mvps)]
        for (i, b) in bots.enumerated() {
            soldiers.append(NetSoldier(id: i, name: b.name, team: b.team, x: b.body.position.x, y: b.body.position.y, z: b.body.position.z,
                                       vx: b.body.velocity.x, vy: b.body.velocity.y, vz: b.body.velocity.z, yaw: b.yaw, pitch: b.pitch,
                                       crouch: b.body.crouchBlend, alive: b.alive, weapon: b.weapon.rawValue, shots: UInt16(truncatingIfNeeded: b.burstLeft),
                                       helmet: b.helmet, armor: b.armor > 0, bomb: b.hasBomb, kills: b.line.kills, deaths: b.line.deaths,
                                       assists: b.line.assists, score: b.line.score, mvps: b.line.mvps,
                                       ping: b.remotePeer.flatMap { peerPing[$0] }))
        }
        var bombName = "none"
        var bombPosition = Vec3.zero
        switch bomb {
        case .none: bombName = "none"
        case .carried: bombName = "carried"
        case .dropped(let p): bombName = "dropped"; bombPosition = p
        case .planted(_, let p): bombName = "planted"; bombPosition = p
        case .defused(let p): bombName = "defused"; bombPosition = p
        case .exploded: bombName = "exploded"
        }
        let timer: Float
        switch match.phase {
        case .freeze: timer = match.phaseTimer
        case .live: timer = bomb.isPlanted ? bombTimeLeft : (isRoundBased ? match.roundTimeLeft : deathmatchTimeLeft)
        default: timer = 0
        }
        let phaseName: String = switch match.phase { case .freeze: "freeze"; case .live: "live"; case .ended: "ended"; case .matchOver: "over" }
        let base = NetSnapshot(tick: netTick, phase: phaseName, round: match.round,
                               scoreT: match.score(of: .terrorist), scoreCT: match.score(of: .counterTerrorist),
                               killsT: match.teamKills[.terrorist] ?? 0, killsCT: match.teamKills[.counterTerrorist] ?? 0,
                               timer: timer, buyTime: match.buyTimeLeft, bomb: bombName,
                               bombX: bombPosition.x, bombY: bombPosition.y, bombZ: bombPosition.z, soldiers: soldiers, you: nil,
                               smokes: smokes.map { s in let c = s.center; return [c.x, c.y, c.z, s.age] },
                               grenades: projectiles.map { [$0.position.x, $0.position.y, $0.position.z, Float(WeaponID.allCases.firstIndex(of: $0.kind) ?? 0)] }
                                   + decoys.map { [$0.position.x, $0.position.y, $0.position.z, Float(WeaponID.allCases.firstIndex(of: .decoy) ?? 0)] },
                               hostages: hostages.map { [$0.body.position.x, $0.body.position.y, $0.body.position.z, $0.alive ? 1 : 0, $0.rescued ? 1 : 0, $0.yaw] },
                               bannerWinner: match.phase == .ended ? match.lastWinner : nil,
                               bannerReason: match.phase == .ended ? match.lastReason?.titleKey : nil,
                               bannerMVP: match.phase == .ended ? match.mvp.map(name(of:)) : nil,
                               hill: mode == .kingOfTheHill ? [Float(hillIndex), match.hillPoints[.terrorist] ?? 0,
                                                               match.hillPoints[.counterTerrorist] ?? 0, hillTimer] : nil,
                               fires: fires.isEmpty ? nil : fires.map { [$0.center.x, $0.center.y, $0.center.z, $0.age] },
                               flags: mode == .captureTheFlag ? netFlags() : nil,
                               wave: mode == .survival ? [Float(match.wave), Float(match.wavesCleared), waveBreak] : nil,
                               vip: vip.map { c -> [Float] in [Float(c.netID), vipExtract] })
        for (i, b) in bots.enumerated() {
            guard let peer = b.remotePeer else { continue }
            var snapshot = base
            snapshot.you = NetSelf(soldier: i, health: b.health, armor: b.armor, helmet: b.helmet, money: b.money,
                                   primary: b.primary?.weapon.rawValue, primaryClip: b.primary?.clip ?? 0, primaryReserve: b.primary?.reserve ?? 0,
                                   pistol: b.pistol?.weapon.rawValue, pistolClip: b.pistol?.clip ?? 0, pistolReserve: b.pistol?.reserve ?? 0,
                                   grenades: Dictionary(uniqueKeysWithValues: b.grenades.map { ($0.key.rawValue, $0.value) }),
                                   slot: b.slot, defuseKit: b.defuseKit, hasBomb: b.hasBomb, actionProgress: b.actionProgress,
                                   actionIsDefuse: b.team == .counterTerrorist, nightVision: b.hasNightVision)
            NetworkService.shared.send(.snapshot(snapshot), to: peer, reliable: false)
        }
        for peer in NetworkService.shared.spectators {
            NetworkService.shared.send(.snapshot(base), to: peer, reliable: false)
        }
    }

    private func netFlags() -> [Float] {
        var out: [Float] = []
        for team in [Team.terrorist, .counterTerrorist] {
            let p = flagPosition(team)
            var state: Float = 0, carrier: Float = -2
            switch flags[team] ?? .atBase {
            case .atBase: break
            case .carried(let c):
                state = 1
                if case .bot(let i) = c { carrier = Float(i) } else { carrier = -1 }
            case .dropped: state = 2
            }
            out += [state, p.x, p.y, p.z, carrier]
        }
        return out + [Float(match.flagCaptures[.terrorist] ?? 0), Float(match.flagCaptures[.counterTerrorist] ?? 0)]
    }

    /// The host's flags in this device's terms: its own soldier is the player, the others are bots in snapshot order.
    private func applyFlags(_ f: [Float], soldiers: [NetSoldier]) {
        guard f.count == 12 else { return }
        let others = soldiers.filter { $0.id != mySoldier }
        for (k, team) in [Team.terrorist, .counterTerrorist].enumerated() {
            let o = k * 5
            let p = Vec3(f[o + 1], f[o + 2], f[o + 3])
            switch Int(f[o]) {
            case 1:
                let id = Int(f[o + 4])
                if id == mySoldier { flags[team] = .carried(.player) }
                else if let j = others.firstIndex(where: { $0.id == id }) { flags[team] = .carried(.bot(j)) }
                else { flags[team] = .dropped(p, 99) }
            case 2: flags[team] = .dropped(p, 99)
            default: flags[team] = .atBase
            }
        }
        match.flagCaptures = [.terrorist: Int(f[10]), .counterTerrorist: Int(f[11])]
    }

    func netEvent(_ event: NetEvent, to peer: String? = nil) {
        guard isNetHost else { return }
        if let peer { NetworkService.shared.send(.event(event), to: peer, reliable: true) } else { NetworkService.shared.broadcast(.event(event), reliable: true) }
    }

    /// Tells every remote player how the match ended for them.
    func netMatchOver(winner: Team?) {
        guard isNetHost else { return }
        var mvp: (String, Int) = (settings.playerName, playerLine.mvps * 3 + playerLine.kills)
        for b in bots where b.line.mvps * 3 + b.line.kills > mvp.1 { mvp = (b.name, b.line.mvps * 3 + b.line.kills) }
        for (i, b) in bots.enumerated() {
            guard let peer = b.remotePeer else { continue }
            let score = resultScore(for: .bot(i))
            let won = mode == .freeForAll ? score.us > score.them : winner == b.team
            let draw = mode != .freeForAll && winner == nil
            netEvent(.matchOver(won: won, draw: draw, scoreUs: score.us, scoreThem: score.them, mvp: mvp.0), to: peer)
        }
        // Spectators see the score as attackers against defenders.
        for peer in NetworkService.shared.spectators {
            let t = resultScore(for: bots.firstIndex { $0.team == .terrorist }.map { .bot($0) } ?? .player)
            netEvent(.matchOver(won: false, draw: winner == nil, scoreUs: t.us, scoreThem: t.them, mvp: mvp.0), to: peer)
        }
    }

    // MARK: Client

    /// Sends the local controls to the host.
    func clientSendInput(dt: Float) {
        sendPings(dt)
        guard !config.spectator else { return }
        inputAccumulator += dt
        guard inputAccumulator >= Self.inputInterval else { return }
        inputAccumulator = 0
        inputSequence &+= 1
        let input = NetInput(sequence: inputSequence, moveX: moveInput.x, moveY: moveInput.y, yaw: yaw, pitch: pitch,
                             held: heldActions.map(\.rawValue), pressed: clientPressed.map(\.rawValue))
        clientPressed.removeAll()
        NetworkService.shared.send(.input(input), reliable: false)
    }

    private func apply(_ s: NetSnapshot) {
        if s.tick <= lastSnapshotTick && lastSnapshotTick - s.tick < 10_000 { return }
        lastSnapshotTick = s.tick
        match.round = s.round
        match.phase = switch s.phase { case "freeze": .freeze; case "ended": .ended; case "over": .matchOver; default: .live }
        match.buyTimeLeft = s.buyTime
        match.teamKills = [.terrorist: s.killsT, .counterTerrorist: s.killsCT]
        match.squadTeam = [playerTeam, playerTeam.opposite]
        match.squadScore = [playerTeam == .terrorist ? s.scoreT : s.scoreCT, playerTeam == .terrorist ? s.scoreCT : s.scoreT]
        match.lastWinner = s.bannerWinner
        match.lastReason = s.bannerReason.flatMap { key in RoundEndReason.allCases.first { $0.titleKey == key } }
        clientBannerMVP = s.bannerMVP
        match.phaseTimer = s.timer
        match.roundTimeLeft = s.timer
        deathmatchTimeLeft = s.timer
        if let f = s.flags { applyFlags(f, soldiers: s.soldiers) }
        if mode == .escort {
            let others = s.soldiers.filter { $0.id != mySoldier }
            if let v = s.vip, v.count == 2 {
                let id = Int(v[0])
                vip = id == mySoldier ? .player : others.firstIndex(where: { $0.id == id }).map { .bot($0) }
                vipExtract = v[1]
            } else {
                vip = nil
                vipExtract = 0
            }
        }
        if let w = s.wave, w.count == 3 {
            match.wave = Int(w[0])
            match.wavesCleared = Int(w[1])
            waveBreak = w[2]
        }
        if let h = s.hill, h.count == 4 {
            hillIndex = max(0, Int(h[0]))
            match.hillPoints = [.terrorist: h[1], .counterTerrorist: h[2]]
            hillTimer = h[3]
        }
        let bombPosition = Vec3(s.bombX, s.bombY, s.bombZ)
        let wasPlanted = bomb.isPlanted
        switch s.bomb {
        case "dropped": bomb = .dropped(bombPosition)
        case "planted": bomb = .planted(site: siteIndex(at: bombPosition) ?? 0, position: bombPosition); bombTimeLeft = s.timer
        case "defused": bomb = .defused(bombPosition)
        case "exploded": bomb = .exploded
        case "carried": bomb = .carried(.player)
        default: bomb = .none
        }
        if bomb.isPlanted && !wasPlanted { bombBeepTimer = 0 }

        // Own soldier.
        if let you = s.you {
            mySoldier = you.soldier
            let me = s.soldiers.first { $0.id == you.soldier }
            if let me {
                if me.team != playerTeam { playerTeam = me.team; match.squadTeam = [playerTeam, playerTeam.opposite] }
                let wasDead = dead
                dead = !me.alive
                let hostPosition = Vec3(me.x, me.y, me.z)
                let error = simd_distance(hostPosition, body.position)
                if wasDead && !dead || error > 1.6 {
                    body.position = hostPosition
                    body.velocity = Vec3(me.vx, me.vy, me.vz)
                    previousEye = body.eyePosition
                    if wasDead && !dead { yaw = me.yaw; pitch = 0 }
                } else if error > 0.05 {
                    body.position += (hostPosition - body.position) * 0.15
                }
                playerLine.kills = me.kills
                playerLine.deaths = me.deaths
                playerLine.assists = me.assists
                playerLine.score = me.score
                playerLine.mvps = me.mvps
            }
            health = you.health
            armor = you.armor
            helmet = you.helmet
            money = you.money
            defuseKit = you.defuseKit
            hasNightVision = you.nightVision ?? false
            hasBomb = you.hasBomb
            func item(_ raw: String?, _ clip: Int, _ reserve: Int) -> InventoryItem? {
                guard let raw, let w = WeaponID(rawValue: raw) else { return nil }
                var it = slots[w.spec.category.slot].flatMap { $0.weapon == w ? $0 : nil } ?? InventoryItem(w)
                if reloadTimer <= 0 { it.clip = clip }
                it.reserve = reserve
                return it
            }
            let primary = item(you.primary, you.primaryClip, you.primaryReserve)
            let pistol = item(you.pistol, you.pistolClip, you.pistolReserve)
            if primary?.weapon != slots[1]?.weapon || pistol?.weapon != slots[2]?.weapon {
                slots[1] = primary
                slots[2] = pistol
                slots[3] = InventoryItem(.knife)
                if slots[currentSlot] == nil && currentSlot != 4 { currentSlot = slots[1] != nil ? 1 : (slots[2] != nil ? 2 : 3); weaponChanged() }
            } else {
                slots[1] = primary
                slots[2] = pistol
            }
            grenades = Dictionary(uniqueKeysWithValues: you.grenades.compactMap { k, v in WeaponID(rawValue: k).map { ($0, v) } })
            plantProgress = you.actionIsDefuse ? 0 : you.actionProgress
            defuseProgress = you.actionIsDefuse ? you.actionProgress : 0
        }

        // Everyone else becomes a puppet bot, smoothed towards the host's positions.
        let others = s.soldiers.filter { $0.id != mySoldier }
        if bots.count != others.count {
            bots = others.enumerated().map { i, o in
                var b = Bot(id: i, name: o.name, team: o.team, difficulty: .normal, rng: &rng)
                b.body.position = Vec3(o.x, o.y, o.z)
                b.remotePeer = "host"
                return b
            }
            netTargets = others.map { Vec3($0.x, $0.y, $0.z) }
            lastShots = others.map(\.shots)
        }
        netPings = [:]
        for (i, o) in others.enumerated() {
            if let p = o.ping { netPings[i] = p }
            var b = bots[i]
            b.name = o.name
            b.team = o.team
            let target = Vec3(o.x, o.y, o.z)
            if !b.alive && o.alive || simd_distance(target, b.body.position) > 6 { b.body.position = target }
            netTargets[i] = target
            b.body.velocity = Vec3(o.vx, o.vy, o.vz)
            b.yaw = o.yaw
            b.pitch = o.pitch
            b.body.crouchBlend = o.crouch
            if b.alive && !o.alive { b.deathTimer = 0 }
            b.alive = o.alive
            b.helmet = o.helmet
            b.armor = o.armor ? 100 : 0
            b.hasBomb = o.bomb
            b.line.kills = o.kills
            b.line.deaths = o.deaths
            b.line.assists = o.assists
            b.line.score = o.score
            b.line.mvps = o.mvps
            if let w = WeaponID(rawValue: o.weapon) {
                switch w.spec.category {
                case .pistol: b.pistol = InventoryItem(w); b.slot = 2
                case .knife: b.slot = 3
                case .grenade: b.grenades = [w: 1]; b.slot = 4
                case .objective: b.slot = 3
                default: b.primary = InventoryItem(w); b.slot = 1
                }
            }
            if i < lastShots.count, o.shots != lastShots[i] {
                lastShots[i] = o.shots
                b.muzzleFlash = 1
                let spec = b.weapon.spec
                let d = simd_distance(b.eye, body.eyePosition)
                if d < 90 { audio.play(spec.sound, at: b.eye, volume: max(0.15, 1 - d / 90) * 0.85) }
                let dir = MathX.forward(yaw: b.yaw, pitch: b.pitch)
                let end = VoxelRaycast.first(origin: b.eye, direction: dir, maxDistance: 80) { x, y, z in self.world.isSolid(x, y, z) }
                effects.addTracer(from: b.eye + dir * 0.7, to: b.eye + dir * (end?.distance ?? 80))
            }
            bots[i] = b
        }

        // Smoke, grenades in flight and hostages.
        let wanted = s.smokes.map { Vec3($0[0], $0[1], $0[2]) }
        smokes.removeAll { smoke in !wanted.contains { simd_distance($0, smoke.center) < 1 } }
        for (k, c) in wanted.enumerated() where !smokes.contains(where: { simd_distance($0.center, c) < 1 }) {
            var cloud = SmokeCloud.make(at: c, world: world)
            cloud.age = s.smokes[k][3]
            smokes.append(cloud)
        }
        let burning = (s.fires ?? []).map { Vec3($0[0], $0[1], $0[2]) }
        fires.removeAll { fire in !burning.contains { simd_distance($0, fire.center) < 1 } }
        for (k, c) in burning.enumerated() where !fires.contains(where: { simd_distance($0.center, c) < 1 }) {
            var fire = FireZone.make(at: c + Vec3(0, 0.5, 0), world: world, owner: .player)
            fire.center = c
            fire.age = s.fires?[k][3] ?? 0
            fires.append(fire)
        }
        projectiles = s.grenades.map { g in
            let kinds = WeaponID.allCases
            let kind = kinds[min(kinds.count - 1, max(0, Int(g[3])))]
            return GrenadeProjectile(kind: kind, position: Vec3(g[0], g[1], g[2]), velocity: .zero, fuse: 99)
        }
        if hostages.count != s.hostages.count {
            hostages = s.hostages.enumerated().map { i, h in Hostage(at: Vec3(h[0], h[1], h[2]), yaw: h[5], skinTone: Hash.unit(i, 3, seed: 5)) }
        }
        for (i, h) in s.hostages.enumerated() {
            hostages[i].body.position = Vec3(h[0], h[1], h[2])
            if hostages[i].alive && h[3] < 0.5 { hostages[i].deathTimer = 0 }
            hostages[i].alive = h[3] > 0.5
            hostages[i].rescued = h[4] > 0.5
            hostages[i].yaw = h[5]
        }
    }

    private func apply(_ e: NetEvent) {
        switch e {
        case .kill(let killer, let victim, let weapon, let headshot, let wallbang):
            let mine = killer == settings.playerName
            addKill(killer: killer, victim: victim, weapon: WeaponID(rawValue: weapon) ?? .knife, headshot: headshot, wallbang: wallbang, playerKill: mine)
            if mine {
                audio.play(.killConfirm, volume: 0.6)
                if victim != settings.playerName { notePlayerKill(headshot: headshot) }
            }
        case .chat(let sender, let text, let team):
            chat.append(ChatEntry(sender: sender, text: text, team: team, time: clock))
            if chat.count > 6 { chat.removeFirst() }
        case .movement(let id, let soldier, let sourceTeam, let x, let y, let z, let volume, let radius):
            guard soldier != mySoldier, let sound = SoundID(rawValue: id) else { return }
            let position = Vec3(x, y, z)
            guard simd_distance(position, listeningPosition) < radius else { return }
            audio.play(sound, at: position, volume: volume)
            if settings.visualSounds && !dead && (!mode.hasTeams || sourceTeam != playerTeam) {
                // Keep host IDs in this client-only cue list; no puppet index lookup is needed.
                let source = Combatant.bot(soldier)
                heardSounds.removeAll { $0.source == source || clock - $0.time > SoundCueRules.lifetime }
                heardSounds.append((source, position, .step, clock))
                if heardSounds.count > SoundCueRules.limit { heardSounds.removeFirst() }
            }
        case .sound(let id, let x, let y, let z, let volume):
            if let sound = SoundID(rawValue: id) { audio.play(sound, at: Vec3(x, y, z), volume: volume) }
        case .explosion(let x, let y, let z):
            effects.explosion(at: Vec3(x, y, z))
            audio.play(.explosion, at: Vec3(x, y, z), volume: 1)
            shake = max(shake, max(0, 1.2 - simd_distance(Vec3(x, y, z), body.position) / 18))
        case .hit(let headshot, let damage):
            hitMarkerTimer = 1
            headshotMarker = headshot
            audio.play(.hitMarker, volume: 0.5)
            if settings.showDamage {
                damageFeed.append(DamageEntry(amount: damage, zoneKey: headshot ? "zone.part.head" : "zone.part.chest", headshot: headshot, time: clock))
                if damageFeed.count > 4 { damageFeed.removeFirst() }
            }
        case .hurt(let fx, let fz, let amount):
            damageFlash = min(1, 0.35 + amount / 50)
            shake = max(shake, min(1, amount / 40))
            audio.play(.hurt, volume: min(1, 0.4 + amount / 60))
            damageAngle = Double(atan2(fx - body.position.x, -(fz - body.position.z)) - yaw)
            damageAngleTimer = 1.2
        case .matchOver(let won, let draw, let us, let them, let mvp):
            match.phase = .matchOver
            releasePointer()
            if config.spectator {
                hud.set(\.matchResult, MatchResult(won: false, draw: draw, scoreUs: us, scoreThem: them, mvpName: mvp, kills: 0, deaths: 0,
                                                   assists: 0, mvps: 0, xp: 0, levelUp: false, level: Progression.shared.level,
                                                   reasonKey: "result.spectated", titleKey: "result.matchOver"))
                return
            }
            let xp = (won ? 150 : 50) + playerLine.kills * 10
            let before = Progression.shared.level
            Progression.shared.addXP(xp)
            hud.set(\.matchResult, MatchResult(won: won, draw: draw, scoreUs: us, scoreThem: them, mvpName: mvp, kills: playerLine.kills,
                                               deaths: playerLine.deaths, assists: playerLine.assists, mvps: playerLine.mvps, xp: xp,
                                               levelUp: Progression.shared.level > before, level: Progression.shared.level, reasonKey: "round.reason.killLimit"))
        }
    }

    /// Smooths puppet soldiers towards the last positions the host sent.
    func clientSmooth(dt: Float) {
        for i in bots.indices where i < netTargets.count {
            let predicted = netTargets[i] + bots[i].body.velocity * (Self.snapshotInterval * 0.5)
            bots[i].body.position = MathX.damp(bots[i].body.position, bots[i].alive ? predicted : netTargets[i], rate: 14, dt: dt)
            bots[i].muzzleFlash = max(0, bots[i].muzzleFlash - dt * 20)
        }
        if case .planted(_, let p) = bomb {
            bombBeepTimer -= dt
            if bombBeepTimer <= 0 {
                audio.play(.bombBeep, at: p, volume: 0.9)
                bombBeepTimer = max(0.12, min(1, bombTimeLeft / 30))
            }
            bombTimeLeft -= dt
        }
    }
}

extension SmokeCloud {
    var center: Vec3 { origin }
}

extension GameSession {
    /// A client starts empty and waits for the host's first snapshot.
    func setupClient() {
        let service = NetworkService.shared
        let me = service.lobby.players.first { $0.id == service.myID }
        playerTeam = me?.team ?? .counterTerrorist
        match = MatchState()
        match.phase = .freeze
        match.squadTeam = [playerTeam, playerTeam.opposite]
        hud.infiniteMoney = false
        if config.spectator {
            // Watching: no soldier of our own, the camera follows the others.
            dead = true
            slots = [3: InventoryItem(.knife)]
        } else {
            slots = [3: InventoryItem(.knife), 2: InventoryItem(playerTeam.startPistol)]
        }
        let list = playerTeam == .terrorist ? world.spawnsT : world.spawnsCT
        let spot = list.first ?? SpawnPoint(position: world.center, yaw: 0)
        body = PlayerBody()
        body.position = spot.position
        previousEye = body.eyePosition
        yaw = spot.yaw
        currentSlot = config.spectator ? 3 : 2
        weaponChanged()
    }
}
