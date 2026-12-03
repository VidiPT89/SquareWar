//
//  NetworkLobbyView.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI

/// Host or join a match on the local network, pick teams and start.
struct NetworkLobbyView: View {
    @Environment(AppRouter.self) private var router
    @Environment(AppSettings.self) private var settings
    @State private var mode: GameMode = .teamDeathmatch
    @State private var map: MapID = .pixelArena
    @State private var bots = 3
    private var service: NetworkService { NetworkService.shared }

    private let modes: [GameMode] = GameMode.allCases.filter(\.hasBots)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("lan.intro")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let error = service.lastError {
                    Label(error, systemImage: "exclamationmark.triangle.fill")
                        .font(.callout)
                        .foregroundStyle(Palette.danger)
                }
                switch service.state {
                case .idle: startChoices
                case .browsing, .joining: hostList
                case .hosting, .joined, .playing: lobby
                }
            }
        }
        .scrollIndicators(.hidden)
        .onChange(of: service.pendingStart) { _, start in
            guard let start, let role = service.role else { return }
            launch(start, role: role)
        }
    }

    private var startChoices: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeader(key: "lan.host")
            OptionRow(key: "play.mode") {
                Picker("play.mode", selection: $mode) {
                    ForEach(modes) { Text($0.titleKey).tag($0) }
                }
                .labelsHidden()
            }
            .onChange(of: mode) { _, m in map = m.defaultMap }
            OptionRow(key: "play.map") {
                Picker("play.map", selection: $map) {
                    ForEach(mode.maps) { Text(LocalizedStringKey($0.titleKey)).tag($0) }
                }
                .labelsHidden()
            }
            if mode != .wingman {
                Stepper(value: $bots, in: 1...5) {
                    Text(String(format: L10n.string(mode == .freeForAll ? "play.playersFFA" : "lan.teamSize"), mode == .freeForAll ? bots * 2 : bots))
                        .font(.callout)
                }
            }
            Text(mode.detailKey).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Button {
                AudioEngine.shared.play(.uiClick)
                service.host(mode: mode, map: map, length: .short, difficulty: settings.botDifficulty, bots: mode == .wingman ? 2 : bots)
            } label: {
                Label("lan.create", systemImage: "antenna.radiowaves.left.and.right").frame(maxWidth: .infinity)
            }
            .buttonStyle(VoxelButtonStyle(kind: .primary))
            SectionHeader(key: "lan.join")
            Button {
                AudioEngine.shared.play(.uiClick)
                service.browse()
            } label: {
                Label("lan.find", systemImage: "magnifyingglass").frame(maxWidth: .infinity)
            }
            .buttonStyle(VoxelButtonStyle(kind: .secondary))
        }
    }

    private var hostList: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                SectionHeader(key: "lan.found")
                Spacer()
                ProgressView().controlSize(.small)
            }
            if service.hosts.isEmpty {
                Text("lan.searching").font(.callout).foregroundStyle(.secondary)
            }
            ForEach(service.hosts) { host in
                Button {
                    AudioEngine.shared.play(.uiClick)
                    service.join(host)
                } label: {
                    HStack {
                        Image(systemName: "desktopcomputer")
                        Text(verbatim: host.name).font(.headline)
                        Spacer()
                        if host.live {
                            Label("lan.watch", systemImage: "eye.fill")
                                .font(.caption.weight(.heavy))
                                .foregroundStyle(Palette.gold)
                        }
                        Image(systemName: "chevron.right")
                    }
                    .padding(10)
                    .background(Color.primary.opacity(0.05), in: PixelCornerShape(step: 3))
                }
                .buttonStyle(.plain)
                .disabled(service.state == .joining)
            }
            Button("common.cancel") { service.stop() }
                .buttonStyle(VoxelButtonStyle(kind: .secondary, compact: true))
        }
    }

    private var lobby: some View {
        let l = service.lobby
        let lobbyMode = GameMode(rawValue: l.mode) ?? .teamDeathmatch
        let lobbyMap = MapID(rawValue: l.map) ?? .pixelArena
        return VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                MapThumbnail(map: lobbyMap)
                    .frame(width: 120, height: 66)
                    .clipShape(PixelCornerShape(step: 3))
                VStack(alignment: .leading, spacing: 3) {
                    Text(lobbyMode.titleKey).font(.headline)
                    Text(LocalizedStringKey(lobbyMap.titleKey)).font(.callout).foregroundStyle(.secondary)
                    Text(String(format: L10n.string(lobbyMode.hasTeams ? "lan.teamSize" : "play.playersFFA"), lobbyMode.hasTeams ? l.botsPerTeam : l.botsPerTeam * 2))
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            if !lobbyMode.hasTeams || lobbyMode.squadOnly {
                VStack(alignment: .leading, spacing: 6) {
                    Label(lobbyMode.squadOnly ? "lan.everyoneTogether" : "lan.everyoneAlone", systemImage: lobbyMode.symbol)
                        .font(.system(.subheadline, design: .rounded, weight: .heavy))
                        .foregroundStyle(Palette.gold)
                    ForEach(l.players) { p in
                        HStack(spacing: 6) {
                            Image(systemName: p.id == service.myID ? "person.fill" : "person")
                            Text(verbatim: p.name).lineLimit(1)
                        }
                        .font(.callout)
                    }
                    let botCount = max(0, (lobbyMode.squadOnly ? l.botsPerTeam : l.botsPerTeam * 2) - l.players.count)
                    if botCount > 0 {
                        Text(String(format: L10n.string("lan.bots"), botCount)).font(.caption).foregroundStyle(.secondary)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Palette.gold.opacity(0.08), in: PixelCornerShape(step: 4))
            }
            HStack(alignment: .top, spacing: 10) {
                ForEach(lobbyMode.hasTeams && !lobbyMode.squadOnly ? [Team.terrorist, .counterTerrorist] : [], id: \.self) { team in
                    VStack(alignment: .leading, spacing: 6) {
                        Label(LocalizedStringKey(team.titleKey), systemImage: team.symbol)
                            .font(.system(.subheadline, design: .rounded, weight: .heavy))
                            .foregroundStyle(team.color)
                        ForEach(l.players.filter { $0.team == team }) { p in
                            HStack(spacing: 6) {
                                Image(systemName: p.id == service.myID ? "person.fill" : "person")
                                Text(verbatim: p.name).lineLimit(1)
                            }
                            .font(.callout)
                        }
                        let botCount = max(0, l.botsPerTeam - l.players.filter { $0.team == team }.count)
                        if botCount > 0 {
                            Text(String(format: L10n.string("lan.bots"), botCount)).font(.caption).foregroundStyle(.secondary)
                        }
                        Button("lan.joinTeam") { service.setTeam(team) }
                            .buttonStyle(VoxelButtonStyle(kind: .secondary, compact: true))
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(team.color.opacity(0.08), in: PixelCornerShape(step: 4))
                }
            }
            if service.role == .host {
                Button {
                    AudioEngine.shared.play(.uiClick)
                    service.startMatch()
                } label: {
                    Label("play.start", systemImage: "play.fill").frame(maxWidth: .infinity)
                }
                .buttonStyle(VoxelButtonStyle(kind: .primary))
            } else {
                Label("lan.waiting", systemImage: "hourglass").font(.callout).foregroundStyle(.secondary)
            }
            Button("lan.leave") { service.stop() }
                .buttonStyle(VoxelButtonStyle(kind: .secondary, compact: true))
        }
    }

    private func launch(_ start: NetStart, role: NetworkRole) {
        let l = start.lobby
        let me = l.players.first { $0.id == service.myID }
        let config = GameConfig(mode: GameMode(rawValue: l.mode) ?? .teamDeathmatch,
                                map: MapID(rawValue: l.map) ?? .pixelArena,
                                team: me?.team == .terrorist ? .attackers : .defenders,
                                botsPerTeam: max(l.botsPerTeam, l.players.filter { $0.team == .terrorist }.count, l.players.filter { $0.team == .counterTerrorist }.count),
                                difficulty: BotDifficulty(rawValue: l.difficulty) ?? .normal,
                                length: MatchLength(rawValue: l.length) ?? .short,
                                network: role,
                                spectator: start.spectate == true)
        router.start(config)
    }
}
