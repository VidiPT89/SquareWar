//
//  EscortMode.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import simd

/// Escort: the attackers walk one of their own, lightly armed, to either site;
/// the defenders win by taking that soldier down or by holding until time runs out.
extension GameSession {
    /// The soldier being escorted this round.
    func isVIP(_ c: Combatant) -> Bool { mode == .escort && vip == c }

    /// The escorted soldier may only carry pistols, so the escort has to do the fighting.
    func vipMayBuy(_ id: WeaponID, by c: Combatant) -> Bool {
        !isVIP(c) || id.spec.category == .pistol
    }

    /// Picks this round's escorted soldier in turn among the attackers and sets their gear:
    /// the main weapon is refunded, armour and helmet come free.
    func setupEscortRound() {
        var squad: [Combatant] = bots.indices.filter { bots[$0].team == .terrorist && bots[$0].remotePeer == nil }.map { .bot($0) }
        squad += bots.indices.filter { bots[$0].team == .terrorist && bots[$0].remotePeer != nil }.map { .bot($0) }
        if playerTeam == .terrorist { squad.insert(.player, at: 0) }
        guard !squad.isEmpty else { vip = nil; return }
        let pick = squad[(match.round - 1) % squad.count]
        vip = pick
        switch pick {
        case .player:
            if let primary = slots[1] {
                earnMoney(primary.weapon.spec.price, reasonKey: "money.vipRefund")
                slots[1] = nil
            }
            grenades = [:]
            armor = 100
            helmet = true
            if slots[2] == nil { slots[2] = InventoryItem(playerTeam.startPistol) }
            currentSlot = 2
            addChat(L10n.string("chat.youAreVip"), sender: nil, team: playerTeam)
        case .bot(let i):
            if let primary = bots[i].primary {
                bots[i].money = MatchRules.clamp(bots[i].money + primary.weapon.spec.price)
                bots[i].primary = nil
            }
            bots[i].armor = 100
            bots[i].helmet = true
            if bots[i].pistol == nil { bots[i].pistol = InventoryItem(bots[i].team.startPistol) }
            bots[i].slot = 2
            if playerTeam == .terrorist { addChat(L10n.format("chat.escortVip", bots[i].name), sender: nil, team: playerTeam) }
        }
        if playerTeam == .counterTerrorist { addChat(L10n.string("chat.stopVip"), sender: nil, team: playerTeam) }
    }

    /// The round result once the escorted soldier is down or has reached a site.
    func escortResult() -> (Team, RoundEndReason)? {
        guard let vip else { return nil }
        guard isAlive(vip) else { return (.counterTerrorist, .vipDown) }
        if vipExtract >= MatchRules.vipExtractTime { return (.terrorist, .vipEscaped) }
        return nil
    }

    /// Counts the time the escorted soldier holds a site; stepping off starts it again.
    func updateEscort(_ dt: Float) {
        guard let vip, isAlive(vip), siteIndex(at: position(of: vip)) != nil else { vipExtract = 0; return }
        if vipExtract == 0 { addChat(L10n.string("chat.vipOnSite"), sender: nil, team: playerTeam) }
        vipExtract += dt
    }

    /// The escorted soldier goes straight for the site; the escort stays close while it is far behind,
    /// and the defenders hold their angles as in bomb rounds.
    func escortGoal(for b: Bot, index i: Int) -> Vec3? {
        let site = world.sites.indices.contains(b.targetSite) ? world.sites[b.targetSite].center : world.center
        guard b.team == .terrorist else { return nil }
        if isVIP(.bot(i)) { return site }
        if let vip, isAlive(vip) {
            let p = position(of: vip)
            if simd_distance(p, b.body.position) > 9 { return p + Vec3(rng.range(-2.5, 2.5), 0, rng.range(-2.5, 2.5)) }
        }
        return site + Vec3(rng.range(-4, 4), 0, rng.range(-4, 4))
    }

    func updateEscortHUD() {
        guard let vip else { hud.set(\.escort, nil); return }
        let p = position(of: vip)
        let toSite = world.sites.map { simd_distance(Vec2(p.x, p.z), Vec2($0.center.x, $0.center.z)) }.min() ?? 0
        let name: String = switch vip {
        case .player: settings.playerName
        case .bot(let i): bots.indices.contains(i) ? bots[i].name : ""
        }
        hud.set(\.escort, EscortStatus(vipName: name, youAreVIP: vip == .player, alive: isAlive(vip),
                                       metresToSite: Int(toSite.rounded()), escorting: playerTeam == .terrorist,
                                       extract: Double(min(1, vipExtract / MatchRules.vipExtractTime) * 20).rounded() / 20))
    }

    /// A gold block over the escorted soldier's head, so both sides know who it is.
    func appendVIPMarker(to frame: inout FrameData, time: Float) {
        guard case .bot(let i)? = vip, bots.indices.contains(i), bots[i].alive else { return }
        let top = bots[i].body.position + Vec3(0, 2.25 + sin(time * 3) * 0.06, 0)
        frame.translucent.append(.box(center: top, size: Vec3(0.28, 0.28, 0.28), color: Vec4(1, 0.72, 0.1, 0.9), emissive: true))
    }
}

extension Combatant {
    /// The id other devices know this soldier by: the bot index, or -1 for the host.
    var netID: Int {
        if case .bot(let i) = self { return i }
        return -1
    }
}
