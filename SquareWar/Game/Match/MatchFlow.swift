//
//  MatchFlow.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import simd

/// Rounds, economy, the bomb, hostages, scoring and the end of the match.
extension GameSession {
    // MARK: Setup

    func setupMatch() {
        match = MatchState()
        playerTeam = {
            switch config.team {
            case .attackers: return .terrorist
            case .defenders: return .counterTerrorist
            case .auto: return rng.unit() < 0.5 ? .terrorist : .counterTerrorist
            }
        }()
        match.squadTeam = [playerTeam, playerTeam.opposite]
        playerLine = Scoreline()
        campaignTally = CampaignTally()
        // Restart runs this again: nothing of the previous match may carry over.
        matchXP = 0
        bombWasPlantedThisRound = false
        lastObjectiveBy = nil
        clutchEnemies = 0
        streakCount = 0
        lastPlayerKill = -10
        lifeKills = 0
        entryUtilityClock = [:]
        money = mode.usesEconomy ? MatchRules.startMoney : 16000
        armsRaceLevel = 0
        slots = [:]
        grenades = [:]
        hasBomb = false
        defuseKit = false
        hasNightVision = false
        armor = 0
        helmet = false
        deathmatchTimeLeft = mode == .teamDeathmatch ? MatchRules.deathmatchTime : MatchRules.shortMatchTime
        match.hillPoints = [.terrorist: 0, .counterTerrorist: 0]
        hillIndex = 0
        hillTimer = MatchRules.hillMoveTime
        fires.removeAll()
        decoys.removeAll()
        if mode == .captureTheFlag { setupFlags() }
        createBots()
        if isNetHost { setupNetwork() }
        if isRoundBased {
            startRound(first: true)
        } else if mode == .survival {
            match.phase = .live
            for i in bots.indices {
                bots[i].respawn(at: playerSpawnPoint(), keepGear: false)
                if bots[i].remotePeer == nil { equipSurvivalBot(i, wave: 1) }
            }
            spawn()
            setupSurvival()
        } else {
            match.phase = .live
            for i in bots.indices { respawnBot(i, keepGear: false) }
            spawn()
        }
        announceChapter()
    }

    private func createBots() {
        bots.removeAll()
        var names = BotNames.all.shuffledDeterministic(&rng)
        let perTeam = mode == .wingman ? 2 : max(1, min(5, config.botsPerTeam))
        var id = 0
        for team in [Team.terrorist, .counterTerrorist] {
            // Free for all: the same number of soldiers, every one of them on their own.
            let count = team == playerTeam ? perTeam - 1 : (mode == .survival ? 0 : perTeam)
            for _ in 0..<max(0, count) {
                let name = names.isEmpty ? "Bot \(id + 1)" : names.removeFirst()
                var bot = Bot(id: id, name: name, team: team, difficulty: config.difficulty, rng: &rng)
                bot.money = mode.usesEconomy ? MatchRules.startMoney : 16000
                bots.append(bot)
                id += 1
            }
        }
    }

    // MARK: Rounds

    func startRound(first: Bool = false) {
        match.phase = .freeze
        match.phaseTimer = MatchRules.freezeTime
        match.roundTimeLeft = roundTime
        match.buyTimeLeft = MatchRules.freezeTime + MatchRules.buyTime
        match.mvp = nil
        match.lastWinner = nil
        match.lastReason = nil
        projectiles.removeAll()
        smokes.removeAll()
        pickups.removeAll()
        sprays.removeAll()
        effects = EffectsSystem()
        effects.quality = settings.effectiveParticles.multiplier
        world.restoreOriginal()
        bomb = .none
        plantProgress = 0
        defuseProgress = 0
        flashBlind = 0
        radioMenu = nil
        spotted.removeAll()

        // The player: alive keeps the gear, dead starts again with a pistol.
        let keep = !dead && !first
        let spawnList = playerTeam == .terrorist ? world.spawnsT : world.spawnsCT
        let spawnPoint = spawnList.first ?? SpawnPoint(position: world.center, yaw: 0)
        if !keep {
            slots = [3: InventoryItem(.knife), 2: InventoryItem(playerTeam.startPistol)]
            grenades = [:]
            armor = 0
            helmet = false
            defuseKit = false
            hasNightVision = false
        } else {
            for s in [1, 2] { if var item = slots[s] { item.reserve = item.weapon.spec.reserve; slots[s] = item } }
            slots[3] = InventoryItem(.knife)
        }
        nightVisionOn = false
        body = PlayerBody()
        body.position = spawnPoint.position
        previousEye = body.eyePosition
        yaw = spawnPoint.yaw
        pitch = 0
        health = 100
        dead = false
        spectating = nil
        playerDamageFrom = [:]
        playerLine.roundKills = 0
        hasBomb = false
        currentSlot = slots[1] != nil ? 1 : 2
        weaponChanged()

        var mateIndex = 1
        var enemyIndex = 0
        for i in bots.indices {
            let list = bots[i].team == .terrorist ? world.spawnsT : world.spawnsCT
            let index: Int
            if bots[i].team == playerTeam { index = mateIndex; mateIndex += 1 } else { index = enemyIndex; enemyIndex += 1 }
            let spot = list.isEmpty ? SpawnPoint(position: world.center, yaw: 0) : list[index % list.count]
            var s = spot
            if index >= list.count { s.position += Vec3(Float(index / list.count) * 0.8, 0, 0.8) }
            bots[i].respawn(at: s, keepGear: bots[i].alive && !first)
            bots[i].line.roundKills = 0
        }

        if mode.hasBomb {
            var carriers: [Combatant] = bots.indices.filter { bots[$0].team == .terrorist }.map { .bot($0) }
            if playerTeam == .terrorist { carriers.append(.player) }
            if let pick = carriers.randomElementDeterministic(&rng) {
                giveBomb(to: pick)
            }
        }
        if mode == .hostageRescue { resetHostages() }
        vip = nil
        vipExtract = 0
        if mode == .escort { setupEscortRound() }
        assignBotPlans()
        // Guests buy for themselves.
        for i in bots.indices where bots[i].remotePeer == nil { botBuy(i) }
        if !first { audio.play(.roundStart, volume: 0.6) }
        if playerTeam == .counterTerrorist, mode.hasBomb {
            addChat(L10n.string(mode == .wingman ? "chat.defendSite" : "chat.defendSites"), sender: nil, team: playerTeam)
        } else if mode.hasBomb {
            addChat(L10n.string(hasBomb ? "chat.youHaveBomb" : "chat.escortBomb"), sender: nil, team: playerTeam)
        } else if mode == .hostageRescue {
            addChat(L10n.string(playerTeam == .counterTerrorist ? "chat.rescueHostages" : "chat.guardHostages"), sender: nil, team: playerTeam)
        }
    }

    func resetHostages() {
        hostages = world.hostageSpots.enumerated().map { i, p in
            Hostage(at: p, yaw: Float(i) * 1.3, skinTone: Hash.unit(i, 3, seed: 5))
        }
    }

    func updateMatch(_ dt: Float) {
        switch match.phase {
        case .freeze:
            match.phaseTimer -= dt
            match.buyTimeLeft -= dt
            if match.phaseTimer <= 0 {
                match.phase = .live
                if isRoundBased { audio.play(.radio, volume: 0.5) }
            }
        case .live:
            if isRoundBased {
                match.buyTimeLeft -= dt
                if match.buyTimeLeft <= 0 && buyOpen { toggleBuy() }
                if !bomb.isPlanted { match.roundTimeLeft -= dt }
                updateBomb(dt)
                if mode == .escort { updateEscort(dt) }
                checkRoundEnd()
            } else {
                switch mode {
                case .teamDeathmatch:
                    deathmatchTimeLeft -= dt
                    let limit = MatchRules.deathmatchKillLimit
                    if deathmatchTimeLeft <= 0 || match.teamKills.values.contains(where: { $0 >= limit }) {
                        let t = match.teamKills[.terrorist] ?? 0, c = match.teamKills[.counterTerrorist] ?? 0
                        finishMatch(winner: t == c ? nil : (t > c ? .terrorist : .counterTerrorist), reason: .killLimit)
                    }
                case .kingOfTheHill:
                    updateHill(dt)
                case .freeForAll:
                    updateFreeForAll(dt)
                case .captureTheFlag:
                    updateCaptureTheFlag(dt)
                case .survival:
                    updateSurvival(dt)
                default:
                    break
                }
                for i in bots.indices where !bots[i].alive && mode.respawnsInMatch {
                    if bots[i].deathTimer > MatchRules.respawnDelay && !matchOver { respawnBot(i, keepGear: false) }
                }
            }
        case .ended:
            match.phaseTimer -= dt
            if match.phaseTimer <= 0 { nextRound() }
        case .matchOver:
            break
        }
    }

    func respawnBot(_ i: Int, keepGear: Bool) {
        let list = mode == .freeForAll ? world.spawnsT + world.spawnsCT : (bots[i].team == .terrorist ? world.spawnsT : world.spawnsCT)
        let spawnPoint: SpawnPoint
        if list.isEmpty {
            spawnPoint = SpawnPoint(position: world.center, yaw: 0)
        } else {
            let enemies = (dead ? [] : [body.position]) + bots.indices.filter { bots[$0].alive && hostile(.bot(i), .bot($0)) }.map { bots[$0].body.position }
            spawnPoint = list.max { a, b in
                (enemies.map { simd_distance($0, a.position) }.min() ?? 0) + rng.range(0, 6) < (enemies.map { simd_distance($0, b.position) }.min() ?? 0) + rng.range(0, 6)
            } ?? list[0]
        }
        bots[i].respawn(at: spawnPoint, keepGear: keepGear)
        bots[i].spawnProtection = MatchRules.spawnProtection
        if mode == .armsRace {
            let weapon = MatchRules.armsRaceLadder[min(bots[i].armsRaceLevel, MatchRules.armsRaceLadder.count - 1)]
            bots[i].primary = nil
            bots[i].pistol = nil
            if weapon.spec.category == .pistol { bots[i].pistol = InventoryItem(weapon); bots[i].slot = 2 }
            else if weapon == .knife { bots[i].slot = 3 }
            else { bots[i].primary = InventoryItem(weapon); bots[i].slot = 1 }
        } else if mode.givesLoadout {
            bots[i].primary = InventoryItem(botDeathmatchWeapon(i))
            bots[i].slot = 1
            bots[i].armor = 100
            bots[i].helmet = true
        }
        bots[i].state = .moving
        planBot(i)
    }

    private func botDeathmatchWeapon(_ i: Int) -> WeaponID {
        let options: [WeaponID] = bots[i].team == .terrorist ? [.ak47, .galil, .sg552, .mac10, .p90] : [.m4a1, .famas, .aug, .tmp, .p90]
        if bots[i].prefersSniper && rng.unit() < 0.5 { return .awp }
        return options[rng.int(options.count)]
    }

    private func checkRoundEnd() {
        guard match.phase == .live else { return }
        let attackers = aliveCount(.terrorist)
        let defenders = aliveCount(.counterTerrorist)
        var exploded = false, defused = false
        if case .exploded = bomb { exploded = true }
        if case .defused = bomb { defused = true }
        if mode == .escort, let (winner, reason) = escortResult() {
            endRound(winner: winner, reason: reason)
            return
        }
        let left = hostages.filter { $0.alive && !$0.rescued }.count
        let rescued = hostages.filter(\.rescued).count
        if let (winner, reason) = MatchRules.roundWinner(mode: mode, attackersAlive: attackers, defendersAlive: defenders,
                                                         timeLeft: match.roundTimeLeft, bombPlanted: bomb.isPlanted,
                                                         bombExploded: exploded, bombDefused: defused,
                                                         hostagesLeft: left, hostagesRescued: rescued) {
            endRound(winner: winner, reason: reason)
        }
    }

    func aliveCount(_ team: Team) -> Int {
        bots.filter { $0.alive && $0.team == team }.count + (playerTeam == team && !dead ? 1 : 0)
    }

    func endRound(winner: Team, reason: RoundEndReason) {
        match.phase = .ended
        match.phaseTimer = MatchRules.roundEndDelay
        match.lastWinner = winner
        match.lastReason = reason
        match.squadScore[match.squad(of: winner)] += 1
        let loser = winner.opposite
        match.lossStreak[winner] = 0
        match.lossStreak[loser, default: 0] += 1
        let winMoney = MatchRules.winReward(reason: reason)
        let lossMoney = MatchRules.lossBonus(streak: match.lossStreak[loser] ?? 1)
        let plantedBonus = (reason == .bombDefused || bombWasPlantedThisRound) && loser == .terrorist ? MatchRules.plantTeamBonus * 2 : 0
        for i in bots.indices {
            let gain = bots[i].team == winner ? winMoney : lossMoney + (bots[i].team == .terrorist ? plantedBonus : 0)
            bots[i].money = MatchRules.clamp(bots[i].money + gain)
            if bots[i].team == winner { bots[i].line.score += 1 }
        }
        let playerGain = playerTeam == winner ? winMoney : lossMoney + (playerTeam == .terrorist ? plantedBonus : 0)
        earnMoney(playerGain, reasonKey: playerTeam == winner ? "money.roundWin" : "money.roundLoss")
        // MVP: most kills this round, the defuser or the planter wins ties.
        var best: (Combatant, Int)?
        if playerTeam == winner { best = (.player, playerLine.roundKills) }
        for (i, b) in bots.enumerated() where b.team == winner && b.line.roundKills > (best?.1 ?? -1) {
            best = (.bot(i), b.line.roundKills)
        }
        if let objective = lastObjectiveBy, team(of: objective) == winner, (best?.1 ?? 0) <= 1 { best = (objective, 0) }
        match.mvp = best?.0
        switch match.mvp {
        case .player?: playerLine.mvps += 1; playerLine.score += 2
        case .bot(let i)?: bots[i].line.mvps += 1
        default: break
        }
        audio.play(playerTeam == winner ? .roundWin : .roundLose, volume: 0.8)
        if playerTeam == winner {
            let pistolsOnly = slots[1] == nil
            let enemiesAtClutch = clutchEnemies
            emit(.roundWon(pistolsOnly: pistolsOnly, aliveEnemiesAtClutch: enemiesAtClutch))
            if !dead { emit(.flawlessRound) }
            matchXP += 30
        } else {
            emit(.roundLost)
            matchXP += 10
        }
        bombWasPlantedThisRound = false
        lastObjectiveBy = nil
        clutchEnemies = 0
        if match.squadScore.contains(where: { $0 >= winTarget }) {
            finishMatch(winner: winner, reason: reason)
        } else if match.round >= roundLimit {
            let s = match.squadScore
            if s[0] == s[1] && mode.hasTeams {
                // A draw goes to overtime: two halves of three rounds with full money, until one squad leads.
                match.overtime += 1
                addChat(L10n.format("chat.overtime", match.overtime), sender: nil, team: playerTeam)
            } else {
                finishMatch(winner: s[0] == s[1] ? nil : match.squadTeam[s[0] > s[1] ? 0 : 1], reason: reason)
            }
        }
    }

    private func nextRound() {
        match.round += 1
        if match.round == halftime + 1 && !match.switchedSides {
            switchSides(money: MatchRules.startMoney)
        } else if match.overtime > 0 {
            let intoOvertime = match.round - maxRounds - 1
            if intoOvertime >= 0 && intoOvertime % MatchRules.overtimeHalf == 0 {
                switchSides(money: MatchRules.overtimeMoney)
            }
        }
        startRound()
    }

    private func switchSides(money startMoney: Int) {
        match.switchedSides = true
        playerTeam = playerTeam.opposite
        match.squadTeam = [match.squadTeam[0].opposite, match.squadTeam[1].opposite]
        match.lossStreak = [.terrorist: 0, .counterTerrorist: 0]
        money = mode.usesEconomy ? startMoney : money
        dead = true
        for i in bots.indices {
            bots[i].team = bots[i].team.opposite
            if mode.usesEconomy { bots[i].money = startMoney }
            bots[i].alive = false
            bots[i].primary = nil
            bots[i].pistol = nil
        }
        addChat(L10n.string("chat.switchSides"), sender: nil, team: playerTeam)
    }

    /// Ends the match. `playerWon` decides the result when there are no teams (free for all).
    func finishMatch(winner: Team?, reason: RoundEndReason, playerWon override: Bool? = nil) {
        match.phase = .matchOver
        netMatchOver(winner: winner)
        let playerWon = override ?? (winner == playerTeam)
        buyOpen = false
        releasePointer()
        matchXP += playerWon ? 150 : 50
        matchXP += playerLine.kills * 10 + playerLine.mvps * 20
        emit(.matchFinished(won: playerWon, mode: mode, map: config.map, difficulty: config.difficulty))
        stats.update {
            $0.matchesPlayed += 1
            if playerWon { $0.matchesWon += 1 }
            $0.modeWins[mode.rawValue, default: 0] += playerWon ? 1 : 0
            $0.modePlayed[mode.rawValue, default: 0] += 1
            $0.mapPlayed[config.map.rawValue, default: 0] += 1
            $0.deaths += playerLine.deaths
            $0.assists += playerLine.assists
        }
        stats.save()
        let levelBefore = Progression.shared.level
        Progression.shared.addXP(matchXP)
        var mvp: (String, Int) = (settings.playerName, playerLine.mvps * 3 + playerLine.kills)
        for b in bots where b.line.mvps * 3 + b.line.kills > mvp.1 { mvp = (b.name, b.line.mvps * 3 + b.line.kills) }
        let finalScore = resultScore
        let chapter = finishChapter(won: playerWon)
        hud.set(\.matchResult, MatchResult(won: playerWon, draw: override == nil && winner == nil, scoreUs: finalScore.us, scoreThem: finalScore.them,
                                           mvpName: mvp.0, kills: playerLine.kills, deaths: playerLine.deaths, assists: playerLine.assists,
                                           mvps: playerLine.mvps, xp: matchXP, levelUp: Progression.shared.level > levelBefore,
                                           level: Progression.shared.level, reasonKey: reason.titleKey,
                                           campaignStars: chapter?.stars, campaignLines: chapter?.lines ?? [],
                                           outroKey: playerWon ? config.campaign?.outroKey : nil))
        audio.play(playerWon ? .roundWin : .roundLose)
    }

    // MARK: Money

    func earnMoney(_ amount: Int, reasonKey: String) {
        guard mode.usesEconomy, amount != 0 else { return }
        let before = money
        money = MatchRules.clamp(money + amount)
        let delta = money - before
        guard delta != 0 else { return }
        moneyPopups.append(MoneyPopup(amount: delta, reasonKey: reasonKey, time: clock))
        if moneyPopups.count > 4 { moneyPopups.removeFirst() }
        if delta > 0 { audio.play(.moneyEarned, volume: 0.5) }
    }

    // MARK: Kills and assists

    func creditKill(attacker: Combatant, victimTeam: Team, weapon: WeaponID, headshot: Bool) {
        let friendly = mode.hasTeams && team(of: attacker) == victimTeam
        let reward = MatchRules.killReward(weapon)
        switch attacker {
        case .player:
            if friendly {
                playerLine.kills -= 1
                earnMoney(-300, reasonKey: "money.teamKill")
            } else {
                playerLine.kills += 1
                playerLine.roundKills += 1
                playerLine.score += 2
                earnMoney(reward, reasonKey: "money.kill")
                matchXP += headshot ? 15 : 10
                notePlayerKill(headshot: headshot)
                if mode == .armsRace { advanceArmsRace(.player, weapon: weapon) }
            }
        case .bot(let i):
            guard bots.indices.contains(i) else { return }
            if friendly {
                bots[i].line.kills -= 1
            } else {
                bots[i].line.kills += 1
                bots[i].line.roundKills += 1
                bots[i].line.score += 2
                bots[i].money = MatchRules.clamp(bots[i].money + (mode.usesEconomy ? reward : 0))
                if mode == .armsRace { advanceArmsRace(.bot(i), weapon: weapon) }
            }
        }
        if !friendly { match.teamKills[team(of: attacker), default: 0] += 1 }
        if isRoundBased {
            // Clutch tracking: the player alone against several.
            if !dead && aliveCount(playerTeam) == 1 && clutchEnemies == 0 {
                clutchEnemies = aliveCount(playerTeam.opposite) + (victimTeam != playerTeam ? 1 : 0)
            }
        }
    }

    func creditAssists(victimDamage: [Combatant: Float], killer: Combatant?, victimTeam: Team) {
        for (who, amount) in victimDamage where amount >= 40 && who != killer && (!mode.hasTeams || team(of: who) != victimTeam) {
            switch who {
            case .player: playerLine.assists += 1; playerLine.score += 1; matchXP += 5
            case .bot(let i): if bots.indices.contains(i) { bots[i].line.assists += 1; bots[i].line.score += 1 }
            }
        }
    }

    private func advanceArmsRace(_ who: Combatant, weapon: WeaponID) {
        let last = MatchRules.armsRaceLadder.count - 1
        switch who {
        case .player:
            if armsRaceLevel >= last && weapon == .knife {
                finishMatch(winner: playerTeam, reason: .armsRaceWon)
                return
            }
            armsRaceLevel = min(last, armsRaceLevel + 1)
            giveArmsRaceWeapon()
            addChat(L10n.format("chat.armsRaceLevel", armsRaceLevel + 1, MatchRules.armsRaceLadder[armsRaceLevel].spec.displayName), sender: nil, team: playerTeam)
        case .bot(let i):
            if bots[i].armsRaceLevel >= last && weapon == .knife {
                finishMatch(winner: bots[i].team, reason: .armsRaceWon)
                return
            }
            bots[i].armsRaceLevel = min(last, bots[i].armsRaceLevel + 1)
            let next = MatchRules.armsRaceLadder[bots[i].armsRaceLevel]
            bots[i].primary = nil
            bots[i].pistol = nil
            if next.spec.category == .pistol { bots[i].pistol = InventoryItem(next); bots[i].slot = 2 }
            else if next == .knife { bots[i].slot = 3 }
            else { bots[i].primary = InventoryItem(next); bots[i].slot = 1 }
            bots[i].drawTimer = 0.5
        }
    }

    // MARK: Bomb

    func giveBomb(to who: Combatant) {
        // Only one soldier ever carries the bomb.
        hasBomb = false
        for i in bots.indices { bots[i].hasBomb = false }
        bomb = .carried(who)
        switch who {
        case .player: hasBomb = true
        case .bot(let i): bots[i].hasBomb = true
        }
    }

    func dropBomb(from p: Vec3) {
        hasBomb = false
        for i in bots.indices { bots[i].hasBomb = false }
        if currentSlot == 5 { currentSlot = slots[1] != nil ? 1 : (slots[2] != nil ? 2 : 3); weaponChanged() }
        var rest = p
        var y = Int(floor(p.y))
        while y > 0 && !world.isSolid(Int(floor(p.x)), y - 1, Int(floor(p.z))) { y -= 1 }
        rest.y = Float(y)
        bomb = .dropped(rest)
    }

    func siteIndex(at p: Vec3) -> Int? {
        world.sites.firstIndex { simd_distance(Vec2($0.center.x, $0.center.z), Vec2(p.x, p.z)) < $0.radius && abs($0.center.y - p.y) < 3.5 }
    }

    func plantBomb(by who: Combatant, at p: Vec3) {
        guard let site = siteIndex(at: p) else { return }
        hasBomb = false
        for i in bots.indices { bots[i].hasBomb = false }
        bomb = .planted(site: site, position: p)
        bombTimeLeft = MatchRules.bombTimer
        bombBeepTimer = 0
        bombWasPlantedThisRound = true
        lastObjectiveBy = who
        audio.play(.bombPlanted, at: p, volume: 1)
        addChat(L10n.format("chat.bombPlanted", world.sites[site].label), sender: nil, team: playerTeam)
        for i in bots.indices where bots[i].team == .terrorist { bots[i].money = MatchRules.clamp(bots[i].money + MatchRules.plantTeamBonus) }
        if playerTeam == .terrorist { earnMoney(MatchRules.plantTeamBonus, reasonKey: "money.plant") }
        if who == .player {
            emit(.bombPlanted)
            playerLine.score += 2
            matchXP += 25
            if currentSlot == 5 { currentSlot = slots[1] != nil ? 1 : 2; weaponChanged() }
        }
        for i in bots.indices { planBot(i) }
    }

    func defuseBomb(by who: Combatant) {
        guard case .planted(_, let p) = bomb else { return }
        bomb = .defused(p)
        lastObjectiveBy = who
        audio.play(.bombDefused, at: p, volume: 1)
        addChat(L10n.string("chat.bombDefused"), sender: nil, team: playerTeam)
        if who == .player {
            emit(.bombDefused)
            playerLine.score += 2
            matchXP += 25
        }
    }

    private func updateBomb(_ dt: Float) {
        switch bomb {
        case .planted(_, let p):
            bombTimeLeft -= dt
            bombBeepTimer -= dt
            if bombBeepTimer <= 0 {
                audio.play(.bombBeep, at: p, volume: 0.9)
                bombBeepTimer = max(0.12, min(1, bombTimeLeft / 30))
            }
            if bombTimeLeft <= 0 { explodeBomb(at: p) }
        case .dropped(let p):
            if playerTeam == .terrorist && !dead && simd_distance(p, body.position) < 1.2 {
                giveBomb(to: .player)
                audio.play(.draw)
                addChat(L10n.string("chat.youHaveBomb"), sender: nil, team: playerTeam)
            }
        default:
            break
        }
    }

    private func explodeBomb(at p: Vec3) {
        bomb = .exploded
        netEvent(.explosion(x: p.x, y: p.y, z: p.z))
        audio.play(.explosion, at: p, volume: 1)
        audio.play(.explosion, volume: 0.6)
        for _ in 0..<4 { effects.explosion(at: p + Vec3(rng.range(-2, 2), rng.range(0, 2), rng.range(-2, 2))) }
        let radius: Float = 22
        let distance = simd_distance(p, body.position)
        // The planter is credited only for enemies: the blast is not a team kill on their own side.
        func blamed(_ victim: Combatant) -> Combatant? { lastObjectiveBy.flatMap { hostile($0, victim) ? $0 : nil } }
        shake = max(shake, 1.2)
        if !dead && distance < radius {
            damagePlayer(500 * pow(1 - distance / radius, 1.6) + (distance < 8 ? 100 : 0), from: p, attacker: blamed(.player), weapon: .c4)
        }
        for i in bots.indices where bots[i].alive {
            let d = simd_distance(p, bots[i].body.position)
            if d < radius {
                damageBot(i, zone: .chest, amount: 500 * pow(1 - d / radius, 1.6) + (d < 8 ? 100 : 0), weapon: .c4, attacker: blamed(.bot(i)),
                          direction: simd_normalize(bots[i].body.position - p + Vec3(0, 0.01, 0)), point: bots[i].body.position + Vec3(0, 1, 0),
                          wallbang: false, explosive: true)
            }
        }
    }

    /// Plant and defuse for the player. Returns true while busy, so the weapon does not fire.
    func handleObjective(_ dt: Float) -> Bool {
        if isNetClient { return plantProgress > 0 || defuseProgress > 0 }
        guard isRoundBased, match.phase == .live else { plantProgress = 0; defuseProgress = 0; return false }
        let use = heldActions.contains(.use)
        if hasBomb, siteIndex(at: body.position) != nil, body.onGround, use || (currentSlot == 5 && heldActions.contains(.fire)) {
            if plantProgress == 0 {
                audio.play(.plantStart, volume: 0.7)
                if currentSlot != 5 { lastSlot = currentSlot; currentSlot = 5; weaponChanged() }
            }
            plantProgress += dt
            if plantProgress >= MatchRules.plantTime {
                plantProgress = 0
                plantBomb(by: .player, at: body.position)
            }
            return true
        }
        plantProgress = 0
        if playerTeam == .counterTerrorist, case .planted(_, let p) = bomb, use, simd_distance(p, body.position) < 1.8 {
            if defuseProgress == 0 { audio.play(.plantStart, volume: 0.6) }
            defuseProgress += dt
            if defuseProgress >= (defuseKit ? MatchRules.defuseKitTime : MatchRules.defuseTime) {
                defuseProgress = 0
                defuseBomb(by: .player)
            }
            return true
        }
        defuseProgress = 0
        if use && playerTeam == .counterTerrorist && pendingPressed.contains(.use), let i = nearestHostage() {
            hostages[i].leader = hostages[i].leader == .player ? nil : .player
            audio.play(.radio, volume: 0.5)
        }
        return false
    }

    // MARK: Hostages

    func nearestHostage() -> Int? {
        hostages.indices.filter { hostages[$0].alive && !hostages[$0].rescued && simd_distance(hostages[$0].body.position, body.position) < 2 }
            .min { simd_distance(hostages[$0].body.position, body.position) < simd_distance(hostages[$1].body.position, body.position) }
    }

    func updateHostages(_ dt: Float) {
        for i in hostages.indices {
            guard hostages[i].alive, !hostages[i].rescued else { continue }
            var h = hostages[i]
            var target: Vec3?
            if let leader = h.leader {
                if isAlive(leader) && team(of: leader) == .counterTerrorist {
                    let lp = position(of: leader)
                    if simd_distance(lp, h.body.position) > 2.2 { target = lp }
                } else {
                    h.leader = nil
                }
            }
            var intent = MoveIntent()
            if let t = target {
                h.repathTimer -= dt
                if h.path.isEmpty || h.repathTimer <= 0 {
                    h.path = nav?.path(from: h.body.position, to: t) ?? [t]
                    h.pathIndex = 0
                    h.repathTimer = 0.8
                }
                if h.pathIndex < h.path.count {
                    let wp = h.path[h.pathIndex]
                    let d = Vec2(wp.x - h.body.position.x, wp.z - h.body.position.z)
                    if simd_length(d) < 0.45 { h.pathIndex += 1 }
                    h.yaw = atan2(d.x, -d.y)
                    intent = MoveIntent(forward: 1, strafe: 0, jump: wp.y - h.body.position.y > 0.6, crouch: false, walk: false, yaw: h.yaw)
                }
            }
            _ = h.body.step(intent: intent, maxSpeed: 5.2, dt: dt, world: world)
            if h.leader != nil, world.rescueZones.contains(where: { $0.contains(h.body.position) }) {
                h.rescued = true
                let leader = h.leader
                h.leader = nil
                audio.play(.moneyEarned, at: h.body.position)
                addChat(L10n.string("chat.hostageRescued"), sender: nil, team: playerTeam)
                for b in bots.indices where bots[b].team == .counterTerrorist { bots[b].money = MatchRules.clamp(bots[b].money + 100) }
                if leader == .player {
                    earnMoney(MatchRules.hostageRescueReward, reasonKey: "money.hostage")
                    emit(.hostageRescued)
                    playerLine.score += 2
                    matchXP += 20
                } else if case .bot(let b)? = leader {
                    bots[b].money = MatchRules.clamp(bots[b].money + MatchRules.hostageRescueReward)
                    bots[b].line.score += 2
                }
                lastObjectiveBy = leader
            }
            hostages[i] = h
        }
    }

    func damageHostage(_ i: Int, amount: Float, attacker: Combatant, point: Vec3, direction: Vec3) {
        guard hostages.indices.contains(i), hostages[i].alive else { return }
        hostages[i].health -= amount
        hostages[i].hitFlash = 1
        effects.blood(at: point, direction: direction, headshot: false)
        if hostages[i].health <= 0 {
            hostages[i].alive = false
            hostages[i].leader = nil
            addKill(killer: name(of: attacker), victim: L10n.string("hud.hostage"), weapon: .knife, headshot: false, wallbang: false, playerKill: attacker == .player)
            if attacker == .player { earnMoney(-MatchRules.hostageKillPenalty, reasonKey: "money.hostageKilled") }
            else if case .bot(let b) = attacker { bots[b].money = MatchRules.clamp(bots[b].money - MatchRules.hostageKillPenalty) }
        }
    }

    // MARK: HUD

    func updateMatchHUD() {
        let t = match.score(of: .terrorist), c = match.score(of: .counterTerrorist)
        switch mode {
        case .teamDeathmatch, .armsRace:
            hud.set(\.scoreT, match.teamKills[.terrorist] ?? 0)
            hud.set(\.scoreCT, match.teamKills[.counterTerrorist] ?? 0)
        case .kingOfTheHill:
            hud.set(\.scoreT, Int(match.hillPoints[.terrorist] ?? 0))
            hud.set(\.scoreCT, Int(match.hillPoints[.counterTerrorist] ?? 0))
            updateHillHUD()
        case .captureTheFlag:
            hud.set(\.scoreT, match.flagCaptures[.terrorist] ?? 0)
            hud.set(\.scoreCT, match.flagCaptures[.counterTerrorist] ?? 0)
            updateFlagHUD()
        case .survival:
            hud.set(\.scoreT, match.wavesCleared)
            hud.set(\.scoreCT, match.wavesCleared)
            updateSurvivalHUD()
        case .freeForAll:
            hud.set(\.scoreT, playerLine.kills)
            hud.set(\.scoreCT, bots.map(\.line.kills).max() ?? 0)
            hud.set(\.ffaPlace, 1 + bots.filter { $0.line.kills > playerLine.kills }.count)
        case .escort:
            hud.set(\.scoreT, t)
            hud.set(\.scoreCT, c)
            updateEscortHUD()
        default:
            hud.set(\.scoreT, t)
            hud.set(\.scoreCT, c)
        }
        hud.set(\.round, match.round)
        hud.set(\.overtime, mode.isRoundBased && match.round > maxRounds)
        hud.set(\.playerTeam, playerTeam)
        hud.set(\.aliveT, aliveCount(.terrorist))
        hud.set(\.aliveCT, aliveCount(.counterTerrorist))
        hud.set(\.roundPhase, match.phase)
        hud.set(\.bombPlanted, bomb.isPlanted)
        hud.set(\.hasBomb, hasBomb)
        hud.set(\.armsRaceLevel, armsRaceLevel)
        hud.set(\.canBuy, canBuyNow && !dead)
        switch match.phase {
        case .freeze:
            hud.set(\.timerText, Self.format(seconds: Int(ceil(match.phaseTimer))))
        case .live:
            if bomb.isPlanted { hud.set(\.timerText, "--:--") }
            else if isRoundBased { hud.set(\.timerText, Self.format(seconds: Int(ceil(match.roundTimeLeft)))) }
            else if mode.givesLoadout { hud.set(\.timerText, Self.format(seconds: Int(ceil(max(0, deathmatchTimeLeft))))) }
            else if mode == .survival && waveBreak > 0 { hud.set(\.timerText, Self.format(seconds: Int(ceil(waveBreak)))) }
            else { hud.set(\.timerText, Self.format(seconds: Int(time))) }
        case .ended, .matchOver:
            break
        }
        if match.phase == .ended, let winner = match.lastWinner, let reason = match.lastReason {
            let mvp = isNetClient ? clientBannerMVP : match.mvp.map(name(of:))
            hud.set(\.roundBanner, RoundBanner(winner: winner, reasonKey: reason.titleKey, mvp: mvp, playerWon: winner == playerTeam))
        } else {
            hud.set(\.roundBanner, nil)
        }
        var rows: [ScoreRow] = [ScoreRow(id: -1, name: settings.playerName, team: playerTeam, line: playerLine, alive: !dead, money: money, isPlayer: true, bomb: hasBomb,
                                         ping: isNetClient ? peerPing.values.first : (isNetHost ? 0 : nil))]
        for (i, b) in bots.enumerated() {
            rows.append(ScoreRow(id: i, name: b.name, team: b.team, line: b.line, alive: b.alive,
                                 money: b.team == playerTeam && !isNetClient ? b.money : nil, isPlayer: false, bomb: b.hasBomb,
                                 ping: isNetHost ? b.remotePeer.flatMap { peerPing[$0] } : (isNetClient ? netPings[i] : nil)))
        }
        rows.sort { $0.line.score != $1.line.score ? $0.line.score > $1.line.score : $0.line.kills > $1.line.kills }
        hud.set(\.scoreRows, rows)
    }

    // MARK: Chat, radio, noise, sprays

    func addChat(_ text: String, sender: String?, team: Team) {
        netEvent(.chat(sender: sender, text: text, team: team))
        chat.append(ChatEntry(sender: sender, text: text, team: team, time: clock))
        if chat.count > 6 { chat.removeFirst() }
    }

    /// Z, X and C open the three radio menus; a number then sends the message.
    func handleRadio() {
        guard mode.hasTeams else { return }
        let pressed = pendingPressed
        for (action, menu) in [(GameAction.radio1, 1), (.radio2, 2), (.radio3, 3)] where pressed.contains(action) {
            radioMenu = radioMenu == menu ? nil : menu
            audio.play(.uiClick, volume: 0.4)
        }
        guard let menu = radioMenu else { return }
        let numbers: [GameAction] = [.slot1, .slot2, .slot3, .slot4, .slot5]
        for (i, action) in numbers.enumerated() where pressed.contains(action) {
            sendRadio(RadioMessage.menu(menu)[i])
            radioMenu = nil
            pendingPressed.remove(action)
        }
    }

    func sendRadio(_ message: RadioMessage) {
        guard hasMatch, mode.hasTeams, !dead else { return }
        if isNetClient {
            NetworkService.shared.send(.radio(message.rawValue), reliable: true)
            audio.play(.radio, volume: Float(settings.voiceVolume))
            return
        }
        audio.play(.radio, volume: Float(settings.voiceVolume))
        addChat(L10n.string(message.textKey), sender: settings.playerName, team: playerTeam)
        botsHear(message)
    }

    /// A sound bots can hear: footsteps, gunshots, explosions.
    func noise(at p: Vec3, radius: Float, from source: Combatant, kind: SoundCue.Kind? = nil) {
        for i in bots.indices where bots[i].alive && hostile(source, .bot(i)) {
            if simd_distance(bots[i].body.position, p) < radius * (bots[i].difficulty.isLow ? 0.6 : 1) {
                bots[i].heardPosition = p
                bots[i].heardTime = clock
            }
        }
        // The same sound, shown to the player when visual sound cues are on.
        if settings.visualSounds && !dead && hostile(source, .player) && simd_distance(body.position, p) < radius {
            heardSounds.removeAll { $0.source == source || clock - $0.time > SoundCueRules.lifetime }
            heardSounds.append((source, p, kind ?? (radius < 20 ? .step : .shot), clock))
            if heardSounds.count > SoundCueRules.limit { heardSounds.removeFirst() }
        }
    }

    /// The sounds to draw around the crosshair, fading out as they age.
    func currentSoundCues() -> [SoundCue] {
        guard settings.visualSounds, !dead else { return [] }
        return heardSounds.enumerated().compactMap { index, sound in
            let age = clock - sound.time
            guard age < SoundCueRules.lifetime else { return nil }
            let d = sound.position - body.position
            let angle = Double(atan2(d.x, -d.z) - yaw)
            return SoundCue(id: index, kind: sound.kind, angle: (angle * 20).rounded() / 20,
                            strength: ((1 - age / SoundCueRules.lifetime) * 10).rounded() / 10)
        }
    }

    func placeSpray() {
        guard let pattern = Progression.shared.selectedSpray else { return }
        let eye = body.eyePosition
        let dir = MathX.forward(yaw: yaw, pitch: pitch)
        guard let hit = VoxelRaycast.first(origin: eye, direction: dir, maxDistance: 4, isSolid: { x, y, z in self.world.block(x, y, z).info.opaque }) else { return }
        sprays.removeAll { $0.owner == -1 }
        sprays.append(Spray(pattern: pattern, position: hit.point, normal: Vec3(Float(hit.normal.x), Float(hit.normal.y), Float(hit.normal.z)), owner: -1))
        audio.play(.smokeHiss, volume: 0.25)
    }
}

/// Small random helpers that use the session's seeded generator.
extension Array {
    func shuffledDeterministic(_ rng: inout SeededRandom) -> [Element] {
        var a = self
        guard a.count > 1 else { return a }
        for i in stride(from: a.count - 1, to: 0, by: -1) {
            let j = rng.int(i + 1)
            a.swapAt(i, j)
        }
        return a
    }

    func randomElementDeterministic(_ rng: inout SeededRandom) -> Element? {
        isEmpty ? nil : self[rng.int(count)]
    }
}

// MARK: - Changing team

extension GameSession {
    /// Offline team matches let the player swap sides from the pause menu.
    var canChangeTeam: Bool {
        // Survival is a squad against waves: there is no other side to join.
        hasMatch && config.network == nil && config.mission == nil && !matchOver && mode.hasTeams && !mode.squadOnly
    }

    /// Moves the player to the other team. One soldier from that side swaps over so the teams stay even.
    /// The player sits out until the next round, or until the respawn in modes that respawn.
    func changeTeam() {
        guard canChangeTeam else { return }
        let old = playerTeam
        let new = old.opposite
        if hasBomb { dropBomb(from: body.position + Vec3(0, 0.6, 0)) }
        if let i = bots.indices.last(where: { bots[$0].team == new && bots[$0].remotePeer == nil }) {
            if bots[i].hasBomb { dropBomb(from: bots[i].body.position + Vec3(0, 0.6, 0)) }
            bots[i].team = old
            bots[i].alive = false
            bots[i].health = 0
            bots[i].deathTimer = 0
            bots[i].primary = nil
            bots[i].pistol = nil
        }
        playerTeam = new
        match.squadTeam.swapAt(0, 1)
        match.squadScore.swapAt(0, 1)
        dead = true
        deathTime = clock
        killedBy = nil
        killCam = nil
        spectating = nil
        respawnTimer = MatchRules.respawnDelay
        zoomLevel = 0
        plantProgress = 0
        defuseProgress = 0
        slots = [3: InventoryItem(.knife)]
        grenades = [:]
        armor = 0
        helmet = false
        defuseKit = false
        lifeKills = 0
        if isRoundBased { assignBotPlans() }
        addChat(L10n.format("chat.changedTeam", L10n.string(new.titleKey)), sender: nil, team: new)
        paused = false
        capturePointer()
    }
}

enum SoundCueRules {
    /// Seconds a sound stays on screen.
    static let lifetime: Double = 1.2
    static let limit = 6
}
