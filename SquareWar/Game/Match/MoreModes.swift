//
//  MoreModes.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import simd

/// Rules of Wingman, King of the Hill and free for all on top of the shared match flow.
extension GameSession {
    // MARK: Round lengths

    /// Wingman plays shorter halves: 12 rounds in a short match, 16 in a long one.
    var maxRounds: Int {
        if let rounds = config.campaign?.rounds { return rounds }
        return mode == .wingman ? (config.length == .short ? 12 : 16) : config.length.maxRounds
    }
    /// Waves a survival match lasts: fewer in the campaign.
    var survivalTarget: Int { config.campaign?.waves ?? MatchRules.survivalWaves }
    var roundsToWin: Int { maxRounds / 2 + 1 }
    var halftime: Int { maxRounds / 2 }
    /// Rounds that end the current period: regulation, then six more for each overtime.
    var roundLimit: Int { maxRounds + match.overtime * MatchRules.overtimeHalf * 2 }
    /// Rounds a squad needs now: more than half of regulation, plus three for each overtime.
    var winTarget: Int { roundsToWin + match.overtime * MatchRules.overtimeHalf }
    var roundTime: Float { mode == .wingman ? MatchRules.wingmanRoundTime : MatchRules.roundTime }

    /// The two numbers on the end-of-match screen: rounds, team kills, hill seconds, or the player's kills against the best bot.
    var resultScore: (us: Int, them: Int) { resultScore(for: .player) }

    /// The same two numbers as seen by any soldier, for the players on other devices.
    func resultScore(for who: Combatant) -> (us: Int, them: Int) {
        let side = team(of: who)
        switch mode {
        case .teamDeathmatch, .armsRace:
            return (match.teamKills[side] ?? 0, match.teamKills[side.opposite] ?? 0)
        case .kingOfTheHill:
            return (Int(match.hillPoints[side] ?? 0), Int(match.hillPoints[side.opposite] ?? 0))
        case .captureTheFlag:
            return (match.flagCaptures[side] ?? 0, match.flagCaptures[side.opposite] ?? 0)
        case .survival:
            return (match.wavesCleared, survivalTarget)
        case .freeForAll:
            var kills: [Combatant: Int] = [.player: playerLine.kills]
            for (i, b) in bots.enumerated() { kills[.bot(i)] = b.line.kills }
            let own = kills[who] ?? 0
            let best = kills.filter { $0.key != who }.values.max() ?? 0
            return (own, best)
        default:
            return (match.score(of: side), match.score(of: side.opposite))
        }
    }

    // MARK: King of the Hill

    /// The zones the hill moves through: the map's own hills, else its bomb sites, else the middle of the map.
    var hills: [BombSite] {
        if !world.hills.isEmpty { return world.hills }
        if !world.sites.isEmpty { return world.sites }
        return [BombSite(label: "A", center: world.center, radius: 5)]
    }

    var activeHill: BombSite { hills[hillIndex % hills.count] }

    func isOnHill(_ p: Vec3) -> Bool {
        let hill = activeHill
        return simd_distance(Vec2(p.x, p.z), Vec2(hill.center.x, hill.center.z)) < hill.radius && abs(p.y - hill.center.y) < 3
    }

    /// Who stands on the hill: one team scores a point a second while it holds it alone.
    func hillHolders() -> Set<Team> {
        var teams: Set<Team> = []
        if !dead && isOnHill(body.position) { teams.insert(playerTeam) }
        for b in bots where b.alive && isOnHill(b.body.position) { teams.insert(b.team) }
        return teams
    }

    func updateHill(_ dt: Float) {
        deathmatchTimeLeft -= dt
        hillTimer -= dt
        if hillTimer <= 0 && hills.count > 1 {
            hillIndex = (hillIndex + 1) % hills.count
            hillTimer = MatchRules.hillMoveTime
            addChat(L10n.format("chat.hillMoved", activeHill.label), sender: nil, team: playerTeam)
            audio.play(.radio, volume: 0.5)
            for i in bots.indices where bots[i].alive { planBot(i) }
        }
        let holders = hillHolders()
        if holders.count == 1, let team = holders.first {
            match.hillPoints[team, default: 0] += dt
        }
        let t = match.hillPoints[.terrorist] ?? 0, c = match.hillPoints[.counterTerrorist] ?? 0
        if max(t, c) >= MatchRules.hillPointsToWin {
            finishMatch(winner: t > c ? .terrorist : .counterTerrorist, reason: .hillHeld)
        } else if deathmatchTimeLeft <= 0 {
            let difference = Int(t) - Int(c)
            finishMatch(winner: difference == 0 ? nil : (difference > 0 ? .terrorist : .counterTerrorist), reason: .hillHeld)
        }
    }

    func updateHillHUD() {
        let holders = hillHolders()
        let holder: HillStatus.Holder
        switch holders.count {
        case 0: holder = .nobody
        case 1: holder = holders.first == playerTeam ? .us : .them
        default: holder = .contested
        }
        let distance = simd_distance(body.position, activeHill.center)
        hud.set(\.hill, HillStatus(label: activeHill.label, holder: holder, movesIn: hills.count > 1 ? Int(ceil(max(0, hillTimer))) : -1,
                                   distance: Int(distance.rounded()), x: activeHill.center.x, z: activeHill.center.z, radius: activeHill.radius))
    }

    /// Most bots head for the hill; a few hunt around it.
    func hillGoal(for b: Bot) -> Vec3 {
        let hill = activeHill
        if b.aggression > 0.8 && rng.unit() < 0.4, let heard = b.heardPosition, clock - b.heardTime < 6 { return heard }
        let angle = rng.range(0, .pi * 2)
        let reach = hill.radius * rng.range(0.1, 0.7)
        return hill.center + Vec3(cos(angle) * reach, 0, sin(angle) * reach)
    }

    // MARK: Free for all

    func updateFreeForAll(_ dt: Float) {
        deathmatchTimeLeft -= dt
        let limit = MatchRules.freeForAllKillLimit
        let best = bots.map(\.line.kills).max() ?? 0
        if playerLine.kills >= limit || best >= limit || deathmatchTimeLeft <= 0 {
            finishMatch(winner: nil, reason: .killLimit, playerWon: playerLine.kills > best)
        }
    }
}
