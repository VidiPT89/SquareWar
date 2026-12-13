//
//  MatchHUD.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI

/// Scores, timer, bomb, players alive and the round number, at the top of the screen.
struct MatchTopBar: View {
    let session: GameSession

    var body: some View {
        let hud = session.hud
        let mode = session.config.mode
        VStack(spacing: 4) {
            if mode == .freeForAll {
                FreeForAllBar(hud: hud)
            } else {
                teamBar(hud: hud, mode: mode)
            }
            if session.settings.showCompass {
                LiveCompass(hud: hud)
            }
        }
    }

    private func teamBar(hud: HUDModel, mode: GameMode) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 0) {
                TeamScore(team: .terrorist, score: hud.scoreT, alive: hud.aliveT, mine: hud.playerTeam == .terrorist, showAlive: mode.isRoundBased)
                VStack(spacing: 1) {
                    if hud.bombPlanted {
                        Image(systemName: "burst.fill")
                            .font(.title3.weight(.heavy))
                            .foregroundStyle(Palette.danger)
                            .symbolEffect(.pulse, options: .repeating)
                            .accessibilityLabel(Text("hud.bombPlanted"))
                    } else {
                        Text(verbatim: hud.timerText)
                            .font(.system(.title3, design: .monospaced, weight: .heavy))
                            .contentTransition(.numericText())
                            .foregroundStyle(hud.roundPhase == .freeze ? Palette.amber : .white)
                    }
                    if mode.isRoundBased {
                        Text(String(format: L10n.string(hud.overtime ? "hud.overtimeRound" : "hud.round"), hud.round))
                            .font(.system(.caption2, design: .rounded, weight: .heavy))
                            .foregroundStyle(hud.overtime ? Palette.amber : .white.opacity(0.7))
                    } else if mode == .armsRace {
                        Text(String(format: L10n.string("hud.armsRaceLevel"), hud.armsRaceLevel + 1, MatchRules.armsRaceLadder.count))
                            .font(.system(.caption2, design: .rounded, weight: .heavy))
                            .foregroundStyle(Palette.amber)
                    }
                }
                .frame(minWidth: 86)
                .padding(.vertical, 5)
                .background(.black.opacity(0.55))
                TeamScore(team: .counterTerrorist, score: hud.scoreCT, alive: hud.aliveCT, mine: hud.playerTeam == .counterTerrorist, showAlive: mode.isRoundBased)
            }
            .clipShape(PixelCornerShape(step: 3))
            if hud.roundPhase == .freeze && mode.isRoundBased {
                Text(hud.canBuy ? "hud.freezeBuy" : "hud.freeze")
                    .font(.system(.caption, design: .rounded, weight: .heavy))
                    .textCase(.uppercase)
                    .foregroundStyle(Palette.amber)
                    .shadow(color: .black, radius: 2)
            }
            if let hill = hud.hill, mode == .kingOfTheHill { HillBadge(hill: hill) }
            if let flags = hud.flags, mode == .captureTheFlag { FlagBadge(flags: flags, team: hud.playerTeam) }
            if let survival = hud.survival, mode == .survival { SurvivalBadge(status: survival) }
            if let escort = hud.escort, mode == .escort, hud.roundPhase != .ended { EscortBadge(status: escort) }
        }
        .accessibilityElement(children: .combine)
    }
}

/// Free for all: the player's kills, the leader's and the place, with the timer.
private struct FreeForAllBar: View {
    let hud: HUDModel

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                Text(verbatim: "\(hud.scoreT)").font(.system(.title2, design: .rounded, weight: .heavy)).monospacedDigit()
                Text("hud.you").font(.system(.caption2, design: .rounded, weight: .heavy)).textCase(.uppercase)
            }
            .foregroundStyle(Palette.gold)
            .frame(minWidth: 76, minHeight: 44)
            .background(Palette.gold.opacity(0.2))
            VStack(spacing: 1) {
                Text(verbatim: hud.timerText)
                    .font(.system(.title3, design: .monospaced, weight: .heavy))
                    .contentTransition(.numericText())
                Text(String(format: L10n.string("hud.ffaPlace"), hud.ffaPlace))
                    .font(.system(.caption2, design: .rounded, weight: .heavy))
                    .foregroundStyle(Palette.amber)
            }
            .frame(minWidth: 86)
            .padding(.vertical, 5)
            .background(.black.opacity(0.55))
            VStack(spacing: 0) {
                Text(verbatim: "\(hud.scoreCT)").font(.system(.title2, design: .rounded, weight: .heavy)).monospacedDigit()
                Text("hud.ffaLeader").font(.system(.caption2, design: .rounded, weight: .heavy)).textCase(.uppercase)
            }
            .foregroundStyle(.white)
            .frame(minWidth: 76, minHeight: 44)
            .background(.black.opacity(HUDPlate.alpha(0.5)))
        }
        .clipShape(PixelCornerShape(step: 3))
        .accessibilityElement(children: .combine)
    }
}

/// King of the Hill: which zone is the hill, who holds it and when it moves.
private struct HillBadge: View {
    let hill: HillStatus

    private var color: Color {
        switch hill.holder {
        case .nobody: .white
        case .us: Palette.success
        case .them: Palette.danger
        case .contested: Palette.gold
        }
    }

    private var stateKey: String {
        switch hill.holder {
        case .nobody: "hud.hill.free"
        case .us: "hud.hill.ours"
        case .them: "hud.hill.theirs"
        case .contested: "hud.hill.contested"
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "crown.fill")
            Text(String(format: L10n.string("hud.hill"), hill.label))
            Text(LocalizedStringKey(stateKey))
            Text(verbatim: "\(hill.distance) m").foregroundStyle(.white.opacity(0.7))
            if hill.movesIn >= 0 {
                Text(String(format: L10n.string("hud.hill.moves"), hill.movesIn)).foregroundStyle(.white.opacity(0.7))
            }
        }
        .font(.system(.caption, design: .rounded, weight: .heavy))
        .foregroundStyle(color)
        .padding(.horizontal, 10).padding(.vertical, 4)
        .background(.black.opacity(0.55), in: PixelCornerShape(step: 3))
        .monospacedDigit()
    }
}

/// Capture the flag: both flags at a glance, and the distance to where the player should go.
private struct FlagBadge: View {
    let flags: FlagStatus
    let team: Team

    private func key(_ state: FlagStatus.State) -> String {
        switch state {
        case .home: "hud.flag.home"
        case .taken: "hud.flag.taken"
        case .dropped: "hud.flag.dropped"
        case .withYou: "hud.flag.withYou"
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 4) {
                Image(systemName: "flag.fill").foregroundStyle(team.color)
                Text(LocalizedStringKey(key(flags.ours))).foregroundStyle(flags.ours == .home ? .white : Palette.danger)
            }
            HStack(spacing: 4) {
                Image(systemName: "flag.fill").foregroundStyle(team.opposite.color)
                Text(LocalizedStringKey(key(flags.theirs))).foregroundStyle(flags.theirs == .home ? .white : Palette.success)
            }
            Text(verbatim: "\(flags.distance) m").foregroundStyle(.white.opacity(0.7))
        }
        .font(.system(.caption, design: .rounded, weight: .heavy))
        .padding(.horizontal, 10).padding(.vertical, 4)
        .background(.black.opacity(0.55), in: PixelCornerShape(step: 3))
        .monospacedDigit()
    }
}

/// Survival: the wave, enemies left, or the countdown to the next wave.
private struct SurvivalBadge: View {
    let status: SurvivalStatus

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "shield.righthalf.filled")
            Text(String(format: L10n.string("hud.wave"), status.wave, status.waves))
            if status.nextIn > 0 {
                Text(String(format: L10n.string("hud.nextWave"), status.nextIn)).foregroundStyle(Palette.amber)
                Text("hud.freezeBuy").foregroundStyle(.white.opacity(0.7))
            } else {
                Text(String(format: L10n.string("hud.enemiesLeft"), status.enemies)).foregroundStyle(Palette.danger)
            }
        }
        .font(.system(.caption, design: .rounded, weight: .heavy))
        .foregroundStyle(.white)
        .padding(.horizontal, 10).padding(.vertical, 4)
        .background(.black.opacity(0.55), in: PixelCornerShape(step: 3))
        .monospacedDigit()
    }
}

private struct TeamScore: View {
    let team: Team
    let score: Int
    let alive: Int
    let mine: Bool
    let showAlive: Bool

    var body: some View {
        HStack(spacing: 6) {
            if team == .counterTerrorist { number }
            VStack(spacing: 2) {
                Image(systemName: team.symbol).font(.caption.weight(.bold))
                if showAlive {
                    HStack(spacing: 2) {
                        ForEach(0..<max(0, min(alive, 5)), id: \.self) { _ in
                            Rectangle().frame(width: 4, height: 7)
                        }
                    }
                }
            }
            if team == .terrorist { number }
        }
        .foregroundStyle(team.color)
        .padding(.horizontal, 10).padding(.vertical, 5)
        .frame(minWidth: 76, minHeight: 44)
        .background(team.color.opacity(mine ? 0.28 : 0.14))
        .background(.black.opacity(HUDPlate.alpha(0.5)))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(LocalizedStringKey(team.titleKey)) + Text(verbatim: " \(score)"))
    }

    private var number: some View {
        Text(verbatim: "\(score)")
            .font(.system(.title2, design: .rounded, weight: .heavy))
            .contentTransition(.numericText())
            .monospacedDigit()
    }
}

/// Who won the round and why.
struct RoundBannerView: View {
    let banner: RoundBanner

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                Image(systemName: banner.winner.symbol)
                Text(String(format: L10n.string("round.wins"), L10n.string(banner.winner.titleKey)))
            }
            .font(.system(size: 30, weight: .heavy, design: .rounded))
            .textCase(.uppercase)
            .foregroundStyle(banner.winner.color)
            Text(LocalizedStringKey(banner.reasonKey))
                .font(.system(.headline, design: .rounded, weight: .bold))
                .foregroundStyle(.white)
            if let mvp = banner.mvp {
                Label(String(format: L10n.string("round.mvp"), mvp), systemImage: "star.fill")
                    .font(.system(.callout, design: .rounded, weight: .bold))
                    .foregroundStyle(Palette.gold)
            }
        }
        .padding(.horizontal, 28).padding(.vertical, 14)
        .background(.black.opacity(0.65), in: PixelCornerShape(step: 5))
        .overlay(PixelCornerShape(step: 5).strokeBorder(banner.winner.color.opacity(0.7), lineWidth: 2))
        .shadow(color: .black.opacity(0.5), radius: 10)
        .transition(.scale(scale: 0.8).combined(with: .opacity))
    }
}

/// The Tab scoreboard.
struct ScoreboardView: View {
    let hud: HUDModel

    /// The ping column appears only when someone in the match is on the network.
    private var showPing: Bool { hud.scoreRows.contains { $0.ping != nil } }

    var body: some View {
        VStack(spacing: 10) {
            if hud.mode == .freeForAll {
                VStack(spacing: 0) {
                    HStack {
                        Label(hud.mode.titleKey, systemImage: hud.mode.symbol)
                            .font(.system(.headline, design: .rounded, weight: .heavy))
                            .foregroundStyle(Palette.gold)
                        Spacer()
                    }
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    header
                    ForEach(hud.scoreRows.sorted { $0.line.kills > $1.line.kills }) { row in
                        ScoreRowView(row: row, showPing: showPing)
                    }
                }
                .background(.black.opacity(0.55), in: PixelCornerShape(step: 4))
            }
            ForEach(hud.mode == .freeForAll ? [] : [Team.terrorist, .counterTerrorist], id: \.self) { team in
                VStack(spacing: 0) {
                    HStack {
                        Label(LocalizedStringKey(team.titleKey), systemImage: team.symbol)
                            .font(.system(.headline, design: .rounded, weight: .heavy))
                            .foregroundStyle(team.color)
                        Spacer()
                        Text(verbatim: "\(team == .terrorist ? hud.scoreT : hud.scoreCT)")
                            .font(.system(.title2, design: .rounded, weight: .heavy))
                            .foregroundStyle(team.color)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 6)
                    header
                    ForEach(hud.scoreRows.filter { $0.team == team }) { row in
                        ScoreRowView(row: row, showPing: showPing)
                    }
                }
                .background(.black.opacity(0.55), in: PixelCornerShape(step: 4))
            }
        }
        .frame(maxWidth: 620)
        .padding(20)
        .accessibilityElement(children: .contain)
    }

    private var header: some View {
        HStack(spacing: 0) {
            Text("score.player").frame(maxWidth: .infinity, alignment: .leading)
            Group {
                Text("score.money")
                Text("score.kills")
                Text("score.assists")
                Text("score.deaths")
                Text("score.mvp")
                Text("score.points")
                if showPing { Text("score.ping") }
            }
            .frame(width: 54)
        }
        .font(.system(.caption2, design: .rounded, weight: .heavy))
        .textCase(.uppercase)
        .foregroundStyle(.white.opacity(0.6))
        .padding(.horizontal, 12).padding(.vertical, 3)
    }
}

private struct ScoreRowView: View {
    let row: ScoreRow
    let showPing: Bool

    private var pingColor: Color {
        guard let p = row.ping else { return .white.opacity(0.4) }
        return p < 60 ? Palette.success : (p < 120 ? Palette.gold : Palette.danger)
    }

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 6) {
                if row.bomb { Image(systemName: "burst.fill").foregroundStyle(Palette.danger).font(.caption) }
                if row.isPlayer { AvatarView(avatar: Progression.shared.selectedAvatar).frame(width: 16, height: 16) }
                Text(verbatim: row.name).lineLimit(1)
                if !row.alive { Image(systemName: "xmark").font(.caption2).foregroundStyle(Palette.danger) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Group {
                Text(verbatim: row.money.map { "$\($0)" } ?? "")
                Text(verbatim: "\(row.line.kills)")
                Text(verbatim: "\(row.line.assists)")
                Text(verbatim: "\(row.line.deaths)")
                Text(verbatim: row.line.mvps > 0 ? "★\(row.line.mvps)" : "")
                Text(verbatim: "\(row.line.score)")
                if showPing { Text(verbatim: row.ping.map { "\($0)" } ?? "BOT").foregroundStyle(pingColor) }
            }
            .frame(width: 54)
            .monospacedDigit()
        }
        .font(.system(.callout, design: .rounded, weight: row.isPlayer ? .heavy : .semibold))
        .foregroundStyle(row.isPlayer ? Palette.gold : .white.opacity(row.alive ? 1 : 0.5))
        .padding(.horizontal, 12).padding(.vertical, 4)
        .background(row.isPlayer ? Palette.gold.opacity(0.12) : .clear)
    }
}

/// The open radio menu: the five lines with their keys.
struct RadioMenuView: View {
    let menu: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(LocalizedStringKey("radio.menu" + String(menu)))
                .font(.system(.caption, design: .rounded, weight: .heavy))
                .textCase(.uppercase)
                .foregroundStyle(Palette.amber)
            ForEach(Array(RadioMessage.menu(menu).enumerated()), id: \.offset) { i, message in
                HStack(spacing: 8) {
                    Text(verbatim: "\(i + 1)").foregroundStyle(Palette.amber).monospacedDigit()
                    Text(LocalizedStringKey(message.textKey))
                }
                .font(.system(.callout, design: .rounded, weight: .bold))
                .foregroundStyle(.white)
            }
        }
        .padding(12)
        .background(.black.opacity(0.6), in: PixelCornerShape(step: 3))
        .transition(.move(edge: .leading).combined(with: .opacity))
    }
}

/// Radio lines and game messages.
struct ChatView: View {
    let hud: HUDModel

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            ForEach(hud.chat) { entry in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    if let sender = entry.sender {
                        Text(verbatim: sender + ":").foregroundStyle(entry.team.color)
                    } else {
                        Image(systemName: "info.circle.fill").foregroundStyle(Palette.amber)
                    }
                    Text(verbatim: entry.text).foregroundStyle(.white)
                }
                .font(.system(.caption, design: .rounded, weight: .bold))
                .shadow(color: .black, radius: 2)
                .transition(.opacity)
            }
        }
        .frame(maxWidth: 360, alignment: .leading)
        .animation(.easeOut(duration: 0.25), value: hud.chat)
        .accessibilityElement(children: .combine)
    }
}

/// "+$300" rising next to the money.
struct MoneyPopupsView: View {
    let hud: HUDModel

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(hud.moneyPopups) { popup in
                HStack(spacing: 6) {
                    Text(verbatim: popup.amount > 0 ? "+$\(popup.amount)" : "-$\(-popup.amount)")
                        .foregroundStyle(popup.amount > 0 ? Palette.success : Palette.danger)
                    Text(LocalizedStringKey(popup.reasonKey)).foregroundStyle(.white.opacity(0.8))
                }
                .font(.system(.caption, design: .rounded, weight: .heavy))
                .shadow(color: .black, radius: 2)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.75), value: hud.moneyPopups)
    }
}

/// Planting or defusing progress.
struct ActionProgressView: View {
    let hud: HUDModel

    var body: some View {
        if hud.actionProgress > 0 {
            VStack(spacing: 6) {
                Text(hud.actionIsDefuse ? "hud.defusing" : "hud.planting")
                    .font(.system(.callout, design: .rounded, weight: .heavy))
                    .textCase(.uppercase)
                    .foregroundStyle(.white)
                ZStack(alignment: .leading) {
                    Rectangle().fill(.white.opacity(0.2))
                    Rectangle().fill(hud.actionIsDefuse ? Palette.counterTerrorist : Palette.terrorist)
                        .frame(width: 240 * hud.actionProgress)
                }
                .frame(width: 240, height: 10)
                .clipShape(PixelCornerShape(step: 2))
            }
            .padding(12)
            .background(.black.opacity(0.55), in: PixelCornerShape(step: 3))
            .accessibilityElement(children: .combine)
            .accessibilityValue(Text(verbatim: "\(Int(hud.actionProgress * 100))%"))
        }
    }
}

/// Whose eyes the dead player watches through.
struct SpectatorLabel: View {
    let name: String

    var body: some View {
        VStack(spacing: 4) {
            Label(String(format: L10n.string("hud.spectating"), name), systemImage: "eye.fill")
                .font(.system(.headline, design: .rounded, weight: .heavy))
            Text("hud.spectateNext")
                .font(.system(.caption, design: .rounded, weight: .semibold))
                .foregroundStyle(.white.opacity(0.7))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 16).padding(.vertical, 8)
        .background(.black.opacity(0.55), in: PixelCornerShape(step: 3))
    }
}

/// The current lesson of the training campaign.
struct MissionPanel: View {
    let status: MissionStatus

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 6) {
                Image(systemName: status.done ? "checkmark.seal.fill" : "graduationcap.fill")
                    .foregroundStyle(status.done ? Palette.success : Palette.amber)
                Text(LocalizedStringKey(status.titleKey))
            }
            .font(.system(.callout, design: .rounded, weight: .heavy))
            Text(verbatim: status.objective)
                .font(.system(.caption, design: .rounded, weight: .bold))
                .foregroundStyle(.white.opacity(0.8))
            ZStack(alignment: .leading) {
                Rectangle().fill(.white.opacity(0.15))
                Rectangle().fill(status.done ? Palette.success : Palette.amber).frame(width: 160 * status.progress)
            }
            .frame(width: 160, height: 6)
        }
        .foregroundStyle(.white)
        .padding(10)
        .background(.black.opacity(HUDPlate.alpha(0.5)), in: PixelCornerShape(step: 3))
        .animation(.spring, value: status.progress)
        .accessibilityElement(children: .combine)
    }
}

/// The end of a match: result, score, personal numbers and XP.
struct MatchResultView: View {
    let result: MatchResult
    let onAgain: (() -> Void)?
    let onLeave: () -> Void
    @State private var shown = false
    @State private var barFilled = false

    var body: some View {
        ZStack {
            Color.black.opacity(0.7).ignoresSafeArea()
            ScrollView(.vertical) {
                VStack(spacing: 18) {
                    Text(LocalizedStringKey(result.titleKey ?? (result.draw ? "result.draw" : (result.won ? "result.victory" : "result.defeat"))))
                        .font(.system(size: 52, weight: .heavy, design: .rounded))
                        .textCase(.uppercase)
                        .foregroundStyle(result.draw ? .white : (result.won ? Palette.success : Palette.danger))
                        .scaleEffect(shown ? 1 : 0.6)
                    Text(verbatim: "\(result.scoreUs) : \(result.scoreThem)")
                        .font(.system(size: 40, weight: .heavy, design: .monospaced))
                        .foregroundStyle(.white)
                    Text(LocalizedStringKey(result.reasonKey))
                        .font(.callout)
                        .foregroundStyle(.white.opacity(0.7))
                    PlayerBanner()
                    if let stars = result.campaignStars {
                        VStack(spacing: 6) {
                            StarRow(count: stars).font(.title2)
                            ForEach(Array(result.campaignLines.enumerated()), id: \.offset) { _, line in
                                Label(line.text, systemImage: line.met ? "checkmark.circle.fill" : "circle")
                                    .font(.callout)
                                    .foregroundStyle(line.met ? Palette.success : .white.opacity(0.6))
                            }
                            if let outro = result.outroKey {
                                Text(LocalizedStringKey(outro))
                                    .font(.callout.italic())
                                    .foregroundStyle(.white.opacity(0.8))
                                    .multilineTextAlignment(.center)
                                    .frame(maxWidth: 460)
                            }
                        }
                    }
                    Label(String(format: L10n.string("round.mvp"), result.mvpName), systemImage: "star.fill")
                        .font(.system(.headline, design: .rounded, weight: .bold))
                        .foregroundStyle(Palette.gold)
                    HStack(spacing: 22) {
                        stat("score.kills", result.kills)
                        stat("score.deaths", result.deaths)
                        stat("score.assists", result.assists)
                        stat("score.mvp", result.mvps)
                    }
                    VStack(spacing: 4) {
                        Text(String(format: L10n.string("result.xp"), shown ? result.xp : 0))
                            .font(.system(.title3, design: .rounded, weight: .heavy))
                            .foregroundStyle(Palette.amber)
                            .contentTransition(.numericText(value: Double(shown ? result.xp : 0)))
                        levelBar
                        if result.levelUp {
                            Label(String(format: L10n.string("result.levelUp"), result.level), systemImage: "arrow.up.circle.fill")
                                .font(.system(.headline, design: .rounded, weight: .heavy))
                                .foregroundStyle(Palette.success)
                        }
                    }
                    HStack(spacing: 12) {
                        if let onAgain {
                            Button(action: onAgain) { Label("result.again", systemImage: "arrow.clockwise") }
                                .buttonStyle(VoxelButtonStyle(kind: .primary))
                        }
                        Button(action: onLeave) { Label("pause.leave", systemImage: "door.left.hand.open") }
                            .buttonStyle(VoxelButtonStyle(kind: .secondary))
                    }
                    .frame(maxWidth: 420)
                }
                .padding(30)
                .background(Palette.ink.opacity(0.92), in: PixelCornerShape(step: 6))
                .overlay(PixelCornerShape(step: 6).strokeBorder(Palette.amber.opacity(0.5), lineWidth: 2))
                .padding()
                .frame(maxWidth: .infinity)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .defaultScrollAnchor(.center)
        }
        .environment(\.colorScheme, .dark)
        .onAppear {
            withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) { shown = true }
            withAnimation(.easeOut(duration: 1.1).delay(0.35)) { barFilled = true }
        }
    }

    /// The level bar fills up to where the match left it.
    private var levelBar: some View {
        let progress = Progression.shared
        let l = Progression.level(forXP: progress.data.xp)
        return HStack(spacing: 8) {
            Text(verbatim: "\(l.level)")
                .font(.system(.caption, design: .rounded, weight: .heavy))
                .foregroundStyle(Palette.ink)
                .frame(minWidth: 26, minHeight: 22)
                .background(Palette.accentGradient, in: PixelCornerShape(step: 2))
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Rectangle().fill(.white.opacity(0.15))
                    Rectangle().fill(Palette.accentGradient)
                        .frame(width: proxy.size.width * (barFilled ? progress.levelProgress : 0))
                }
            }
            .frame(height: 6)
        }
        .frame(width: 260)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(String(format: L10n.string("profile.level"), l.level, Progression.maxLevel)))
    }

    private func stat(_ key: LocalizedStringKey, _ value: Int) -> some View {
        VStack(spacing: 2) {
            Text(verbatim: "\(shown ? value : 0)")
                .font(.system(.title2, design: .rounded, weight: .heavy))
                .foregroundStyle(.white)
                .contentTransition(.numericText(value: Double(shown ? value : 0)))
            Text(key)
                .font(.system(.caption2, design: .rounded, weight: .heavy))
                .textCase(.uppercase)
                .foregroundStyle(.white.opacity(0.6))
        }
        .accessibilityElement(children: .combine)
    }
}

/// A short toast when an achievement unlocks.
struct AchievementToast: View {
    let achievement: Achievement

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: achievement.symbol)
                .font(.title2.weight(.bold))
                .foregroundStyle(Palette.gold)
            VStack(alignment: .leading, spacing: 2) {
                Text("achievement.unlocked")
                    .font(.system(.caption2, design: .rounded, weight: .heavy))
                    .textCase(.uppercase)
                    .foregroundStyle(Palette.amber)
                Text(LocalizedStringKey(achievement.titleKey))
                    .font(.system(.headline, design: .rounded, weight: .heavy))
                    .foregroundStyle(.white)
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 10)
        .background(.black.opacity(0.75), in: PixelCornerShape(step: 4))
        .overlay(PixelCornerShape(step: 4).strokeBorder(Palette.gold.opacity(0.6), lineWidth: 1.5))
        .transition(.move(edge: .top).combined(with: .opacity))
    }
}

/// A heading strip under the scores: the four points, ticks every 15 degrees, and the named places ahead.
/// Reads the heading in its own body: the heading changes every frame while turning, and only the strip should redraw, not the scores beside it.
private struct LiveCompass: View {
    let hud: HUDModel

    var body: some View {
        CompassStrip(yaw: hud.playerYaw, marks: hud.compassMarks, team: hud.playerTeam)
    }
}

struct CompassStrip: View {
    let yaw: Float
    let marks: [CompassMark]
    let team: Team

    /// Half the angle the strip covers, either side of straight ahead.
    private let halfSpan: Float = .pi / 3

    var body: some View {
        Canvas { context, size in
            let mid = size.width / 2
            func x(for bearing: Float) -> CGFloat? {
                var rel = bearing - yaw
                rel = atan2(sin(rel), cos(rel))
                guard abs(rel) <= halfSpan else { return nil }
                return mid + CGFloat(rel / halfSpan) * (mid - 8)
            }
            for step in 0..<24 {
                let bearing = Float(step) * .pi / 12
                guard let px = x(for: bearing) else { continue }
                let cardinal = step % 6 == 0
                let fade = 1 - abs(Double(px - mid) / Double(mid))
                if cardinal {
                    let name = L10n.string(["compass.n", "compass.e", "compass.s", "compass.w"][step / 6])
                    context.draw(Text(verbatim: name).font(.system(size: 11, weight: .heavy, design: .rounded)).foregroundStyle(.white.opacity(0.35 + fade * 0.65)),
                                 at: CGPoint(x: px, y: size.height * 0.42))
                } else {
                    let h: CGFloat = step % 2 == 0 ? 6 : 3
                    context.fill(Path(CGRect(x: px - 0.75, y: size.height - h - 2, width: 1.5, height: h)), with: .color(.white.opacity(0.25 + fade * 0.5)))
                }
            }
            for mark in marks {
                guard let px = x(for: mark.bearing) else { continue }
                let color: Color
                switch mark.kind {
                case .site, .hill: color = Palette.amber
                case .ourFlag: color = team == .terrorist ? Palette.terrorist : Palette.counterTerrorist
                case .theirFlag: color = team == .terrorist ? Palette.counterTerrorist : Palette.terrorist
                }
                let box = CGRect(x: px - 8, y: 1, width: 16, height: 14)
                context.fill(Path(box), with: .color(.black.opacity(0.55)))
                context.stroke(Path(box), with: .color(color), lineWidth: 1.2)
                if mark.label.isEmpty {
                    context.draw(Image(systemName: "flag.fill"), in: box.insetBy(dx: 3, dy: 2))
                } else {
                    context.draw(Text(verbatim: mark.label).font(.system(size: 10, weight: .heavy, design: .rounded)).foregroundStyle(color),
                                 at: CGPoint(x: box.midX, y: box.midY))
                }
            }
            context.fill(Path(CGRect(x: mid - 1, y: size.height - 9, width: 2, height: 9)), with: .color(Palette.amber))
        }
        .frame(width: 240, height: 26)
        .background(.black.opacity(HUDPlate.alpha(0.3)), in: PixelCornerShape(step: 2))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Escort: who walks to the site, how far it is, and whose job is what.
private struct EscortBadge: View {
    let status: EscortStatus

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: status.youAreVIP ? "star.fill" : "figure.walk.motion")
                .foregroundStyle(Palette.gold)
            if status.youAreVIP && status.extract > 0 {
                Text(String(format: L10n.string("hud.vip.extracting"), Int(status.extract * 100)))
                    .foregroundStyle(Palette.success)
            } else if status.youAreVIP {
                Text(String(format: L10n.string("hud.vip.you"), status.metresToSite))
            } else if status.alive && status.extract > 0 {
                Text(String(format: L10n.string("hud.vip.extracting"), Int(status.extract * 100)))
                    .foregroundStyle(status.escorting ? Palette.success : Palette.danger)
            } else if status.alive {
                Text(String(format: L10n.string(status.escorting ? "hud.vip.escort" : "hud.vip.stop"), status.vipName, status.metresToSite))
            } else {
                Text("hud.vip.down")
            }
        }
        .font(.system(.caption, design: .rounded, weight: .heavy))
        .foregroundStyle(.white)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(.black.opacity(0.55), in: PixelCornerShape(step: 2))
    }
}

/// The player's avatar and name on their chosen card, with their level.
struct PlayerBanner: View {
    @Environment(AppSettings.self) private var settings

    var body: some View {
        let progress = Progression.shared
        HStack(spacing: 10) {
            AvatarView(avatar: progress.selectedAvatar).frame(width: 30, height: 30)
            Text(verbatim: settings.playerName).font(.system(.headline, design: .rounded, weight: .heavy))
            Spacer(minLength: 12)
            Text(String(format: L10n.string("profile.level"), progress.level, Progression.maxLevel))
                .font(.caption.weight(.bold))
                .foregroundStyle(.white.opacity(0.8))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12).padding(.vertical, 8)
        .frame(width: 320)
        .background(CardBackground(card: progress.selectedCard).clipShape(PixelCornerShape(step: 4)))
        .accessibilityElement(children: .combine)
    }
}
