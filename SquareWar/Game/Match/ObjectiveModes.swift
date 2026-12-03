//
//  ObjectiveModes.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import simd

/// Where a team's flag is.
enum FlagState: Equatable {
    case atBase
    case carried(Combatant)
    /// On the ground, with the seconds left before it goes home by itself.
    case dropped(Vec3, Float)
}

/// Rules of capture the flag and survival on top of the shared match flow.
extension GameSession {
    // MARK: Capture the flag

    /// Each flag stands at its team's spawn: the spawn point nearest the middle of the spawn area.
    func flagBase(_ team: Team) -> Vec3 {
        let list = team == .terrorist ? world.spawnsT : world.spawnsCT
        guard !list.isEmpty else { return world.center + Vec3(team == .terrorist ? -10 : 10, 0, 0) }
        let middle = list.map(\.position).reduce(.zero, +) / Float(list.count)
        let nearest = list.min { simd_distance($0.position, middle) < simd_distance($1.position, middle) } ?? list[0]
        return nearest.position
    }

    /// Where the flag is drawn and touched.
    func flagPosition(_ team: Team) -> Vec3 {
        switch flags[team] ?? .atBase {
        case .atBase: return flagBase(team)
        case .carried(let c): return position(of: c)
        case .dropped(let p, _): return p
        }
    }

    func carriesFlag(_ c: Combatant) -> Bool {
        for team in [Team.terrorist, .counterTerrorist] { if case .carried(c)? = flags[team] { return true } }
        return false
    }

    func setupFlags() {
        flags = [.terrorist: .atBase, .counterTerrorist: .atBase]
        match.flagCaptures = [.terrorist: 0, .counterTerrorist: 0]
    }

    func updateCaptureTheFlag(_ dt: Float) {
        deathmatchTimeLeft -= dt
        var changed = false
        for team in [Team.terrorist, .counterTerrorist] {
            switch flags[team] ?? .atBase {
            case .carried(let c) where !isAlive(c):
                flags[team] = .dropped(position(of: c), MatchRules.flagReturnTime)
                addChat(L10n.format("chat.flagDropped", name(of: c)), sender: nil, team: playerTeam)
                changed = true
            case .dropped(let p, let left):
                if left - dt <= 0 {
                    flags[team] = .atBase
                    addChat(L10n.format("chat.flagReturned", L10n.string(team.titleKey)), sender: nil, team: playerTeam)
                    changed = true
                } else {
                    flags[team] = .dropped(p, left - dt)
                }
            default:
                break
            }
        }
        var soldiers: [Combatant] = dead ? [] : [.player]
        soldiers += bots.indices.filter { bots[$0].alive }.map { .bot($0) }
        for c in soldiers {
            let side = team(of: c), enemy = side.opposite
            let feet = position(of: c)
            func near(_ p: Vec3) -> Bool { simd_distance(Vec2(p.x, p.z), Vec2(feet.x, feet.z)) < MatchRules.flagTouch && abs(p.y - feet.y) < 2 }
            switch flags[enemy] ?? .atBase {
            case .atBase where near(flagBase(enemy)), .dropped where near(flagPosition(enemy)):
                flags[enemy] = .carried(c)
                addChat(L10n.format(side == playerTeam ? "chat.flagTakenUs" : "chat.flagTakenThem", name(of: c)), sender: nil, team: playerTeam)
                audio.play(.radio, volume: 0.6)
                changed = true
            default:
                break
            }
            if case .dropped = flags[side] ?? .atBase, near(flagPosition(side)) {
                flags[side] = .atBase
                addChat(L10n.format("chat.flagReturned", L10n.string(side.titleKey)), sender: nil, team: playerTeam)
                addScore(c, 2)
                changed = true
            }
            if case .carried(c)? = flags[enemy], flags[side] == .atBase, near(flagBase(side)) {
                flags[enemy] = .atBase
                match.flagCaptures[side, default: 0] += 1
                addScore(c, 6)
                if c == .player { matchXP += 40 }
                addChat(L10n.format("chat.flagCaptured", name(of: c)), sender: nil, team: playerTeam)
                audio.play(side == playerTeam ? .roundWin : .roundLose, volume: 0.7)
                changed = true
            }
        }
        if changed { for i in bots.indices where bots[i].alive && bots[i].remotePeer == nil { planBot(i) } }
        let t = match.flagCaptures[.terrorist] ?? 0, ct = match.flagCaptures[.counterTerrorist] ?? 0
        if max(t, ct) >= MatchRules.flagCapturesToWin {
            finishMatch(winner: t > ct ? .terrorist : .counterTerrorist, reason: .flagsCaptured)
        } else if deathmatchTimeLeft <= 0 {
            finishMatch(winner: t == ct ? nil : (t > ct ? .terrorist : .counterTerrorist), reason: .flagsCaptured)
        }
    }

    private func addScore(_ c: Combatant, _ points: Int) {
        switch c {
        case .player: playerLine.score += points
        case .bot(let i): if bots.indices.contains(i) { bots[i].line.score += points }
        }
    }

    /// Carriers run home, a share of the team hunts the enemy's carrier or picks up a dropped flag,
    /// the bold go for the enemy flag and the rest guard their own.
    func flagGoal(for b: Bot, index i: Int) -> Vec3 {
        let me = Combatant.bot(i), own = b.team, enemy = own.opposite
        func jitter(_ r: Float) -> Vec3 { Vec3(rng.range(-r, r), 0, rng.range(-r, r)) }
        if case .carried(me)? = flags[enemy] { return flagBase(own) }
        switch flags[own] ?? .atBase {
        case .carried(let c) where b.aggression > 0.3 || b.id % 2 == 0: return position(of: c)
        case .dropped(let p, _): return p
        default: break
        }
        if case .carried(let c)? = flags[enemy], b.id % 3 == 0 { return position(of: c) + jitter(3) }
        if b.aggression > 0.45 || b.id % 2 == 1 { return flagPosition(enemy) }
        return flagBase(own) + jitter(5)
    }

    /// Keeps a bot's goal on a moving target (a carrier, a dropped flag) without repathing every step.
    func decideFlag(_ i: Int) {
        guard bots[i].state == .moving || bots[i].state == .holding else { return }
        let goal = flagGoal(for: bots[i], index: i)
        if bots[i].goal.map({ simd_distance($0, goal) > 3 }) ?? true {
            bots[i].goal = goal
            bots[i].path = []
            bots[i].state = .moving
        }
    }

    func updateFlagHUD() {
        func state(_ team: Team) -> FlagStatus.State {
            switch flags[team] ?? .atBase {
            case .atBase: .home
            case .carried(.player): .withYou
            case .carried: .taken
            case .dropped: .dropped
            }
        }
        let theirs = flagPosition(playerTeam.opposite), home = flagBase(playerTeam)
        let target = carriesFlag(.player) ? home : theirs
        hud.set(\.flags, FlagStatus(ours: state(playerTeam), theirs: state(playerTeam.opposite),
                                    distance: Int(simd_distance(body.position, target).rounded())))
    }

    // MARK: Survival

    var isSurvivalBreak: Bool { mode == .survival && waveBreak > 0 }

    func setupSurvival() {
        match.wave = 0
        match.wavesCleared = 0
        waveBreak = MatchRules.survivalFirstBreak
        addChat(L10n.format("chat.waveSoon", Int(waveBreak)), sender: nil, team: playerTeam)
    }

    func updateSurvival(_ dt: Float) {
        if waveBreak > 0 {
            waveBreak -= dt
            if waveBreak <= 0 { startWave() }
            return
        }
        let squad = (dead ? 0 : 1) + bots.filter { $0.alive && $0.team == playerTeam }.count
        let enemies = bots.filter { $0.alive && $0.team != playerTeam }.count
        if squad == 0 {
            finishMatch(winner: playerTeam.opposite, reason: .squadDown, playerWon: false)
        } else if enemies == 0 {
            waveCleared()
        }
    }

    private func startWave() {
        match.wave += 1
        let wave = match.wave
        // Last wave's enemies always sit after the squad in the list, so removing them keeps squad indices.
        bots.removeAll { $0.team != playerTeam && $0.remotePeer == nil }
        spotted = spotted.filter { bots.indices.contains($0.key) }
        for i in bots.indices { bots[i].enemy = nil; bots[i].lastSeenPosition = nil; bots[i].heardPosition = nil }
        let squadSize = 1 + bots.count
        let count = min(MatchRules.survivalMaxEnemies, 2 + wave + squadSize / 2)
        let ladder = BotDifficulty.allCases
        let ceiling = ladder.firstIndex(of: config.difficulty) ?? 2
        let level = ladder[min(ceiling, (wave - 1) / 2)]
        var names = BotNames.all.shuffledDeterministic(&rng)
        let spawns = playerTeam.opposite == .terrorist ? world.spawnsT : world.spawnsCT
        for k in 0..<count {
            let name = names.isEmpty ? "Raider \(k + 1)" : names.removeFirst()
            var bot = Bot(id: bots.count, name: name, team: playerTeam.opposite, difficulty: level, rng: &rng)
            bot.money = 0
            bots.append(bot)
            let i = bots.count - 1
            let spot = spawns.isEmpty ? SpawnPoint(position: world.center, yaw: 0) : spawns[k % spawns.count]
            bots[i].respawn(at: spot, keepGear: false)
            equipSurvivalBot(i, wave: wave)
            bots[i].state = .moving
            planBot(i)
        }
        addChat(L10n.format("chat.waveStart", wave, count), sender: nil, team: playerTeam)
        audio.play(.roundStart, volume: 0.7)
    }

    private func waveCleared() {
        match.wavesCleared = match.wave
        stats.update { $0.bestSurvivalWave = max($0.bestSurvivalWave, match.wavesCleared) }
        if match.wave >= MatchRules.survivalWaves {
            finishMatch(winner: playerTeam, reason: .wavesSurvived, playerWon: true)
            return
        }
        waveBreak = MatchRules.survivalBreak
        earnMoney(MatchRules.survivalWaveReward + match.wave * 250, reasonKey: "money.waveCleared")
        for i in bots.indices where bots[i].team == playerTeam && bots[i].remotePeer == nil {
            bots[i].money = MatchRules.clamp(bots[i].money + MatchRules.survivalWaveReward + match.wave * 250)
        }
        matchXP += 30
        addChat(L10n.format("chat.waveCleared", match.wave), sender: nil, team: playerTeam)
        audio.play(.roundWin, volume: 0.7)
        // The fallen of the squad come back for the break, in time to buy.
        if dead { spawn() }
        let spawns = playerTeam == .terrorist ? world.spawnsT : world.spawnsCT
        for i in bots.indices where bots[i].team == playerTeam && !bots[i].alive {
            let spot = spawns.isEmpty ? SpawnPoint(position: world.center, yaw: 0) : spawns[(i + 1) % spawns.count]
            bots[i].respawn(at: spot, keepGear: false)
            if bots[i].remotePeer == nil { equipSurvivalBot(i, wave: match.wave + 1) }
            bots[i].state = .moving
            planBot(i)
        }
    }

    /// Enemies get better guns and armour as the waves go on; squad bots carry a rifle.
    func equipSurvivalBot(_ i: Int, wave: Int) {
        let ally = bots[i].team == playerTeam
        let pick: [WeaponID]
        switch ally ? max(wave, 5) : wave {
        case ...2: pick = [.glock, .usp, .deagle, .fiveseven]
        case 3...4: pick = [.mp5, .mac10, .tmp, .p90, .m3]
        case 5...6: pick = [.galil, .famas, .p90, .xm1014, .mp5]
        case 7...8: pick = [.ak47, .m4a1, .galil, .famas, .sg552]
        default: pick = [.ak47, .m4a1, .sg552, .aug, .awp, .m249]
        }
        let weapon = pick[rng.int(pick.count)]
        bots[i].primary = nil
        bots[i].pistol = InventoryItem(bots[i].team.startPistol)
        if weapon.spec.category == .pistol {
            bots[i].pistol = InventoryItem(weapon)
            bots[i].slot = 2
        } else {
            bots[i].primary = InventoryItem(weapon)
            bots[i].slot = 1
        }
        bots[i].armor = wave >= 4 || ally ? 100 : 0
        bots[i].helmet = wave >= 6 || ally
        bots[i].grenades = wave >= 6 && rng.unit() < 0.4 ? [.heGrenade: 1] : [:]
    }

    /// Enemies hunt the nearest member of the squad; squad bots stay near the player and fight what they hear.
    func survivalGoal(for b: Bot) -> Vec3? {
        func jitter(_ r: Float) -> Vec3 { Vec3(rng.range(-r, r), 0, rng.range(-r, r)) }
        if b.team != playerTeam {
            var targets: [Vec3] = dead ? [] : [body.position]
            targets += bots.filter { $0.alive && $0.team == playerTeam }.map(\.body.position)
            return targets.min { simd_distance($0, b.body.position) < simd_distance($1, b.body.position) }.map { $0 + jitter(4) }
        }
        if b.aggression > 0.6, clock - b.heardTime < 6, let heard = b.heardPosition { return heard }
        return dead ? nil : body.position + jitter(4)
    }

    func decideSurvival(_ i: Int) {
        guard bots[i].state == .moving || bots[i].state == .holding, let goal = survivalGoal(for: bots[i]) else { return }
        if bots[i].goal.map({ simd_distance($0, goal) > 7 }) ?? true {
            bots[i].goal = goal
            bots[i].path = []
            bots[i].state = .moving
        }
    }

    func updateSurvivalHUD() {
        let enemies = bots.filter { $0.alive && $0.team != playerTeam }.count
        hud.set(\.survival, SurvivalStatus(wave: max(1, match.wave + (waveBreak > 0 ? 1 : 0)), waves: MatchRules.survivalWaves,
                                           enemies: enemies, nextIn: waveBreak > 0 ? Int(ceil(waveBreak)) : 0))
    }
}
