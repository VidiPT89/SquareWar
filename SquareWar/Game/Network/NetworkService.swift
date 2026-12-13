//
//  NetworkService.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import MultipeerConnectivity
import Observation

/// Finds, hosts and joins matches on the local network (Wi-Fi, Ethernet or peer-to-peer Wi-Fi)
/// with MultipeerConnectivity. The host runs the match; clients send their controls and draw what the host sends.
@Observable
final class NetworkService: NSObject {
    static let shared = NetworkService()
    static let serviceType = "sqwar-lan"

    enum State: Equatable { case idle, hosting, browsing, joining, joined, playing }

    struct FoundHost: Identifiable, Equatable {
        let peer: MCPeerID
        var id: String { peer.displayName }
        var name: String { peer.displayName.components(separatedBy: "#").first ?? peer.displayName }
        /// The match has started: joining means watching.
        var live = false
    }

    static let maxSpectators = 4

    private(set) var state: State = .idle
    private(set) var role: NetworkRole?
    private(set) var hosts: [FoundHost] = []
    private(set) var lobby = LobbyState(mode: GameMode.teamDeathmatch.rawValue, map: MapID.pixelArena.rawValue,
                                        length: MatchLength.short.rawValue, difficulty: BotDifficulty.normal.rawValue,
                                        botsPerTeam: 3, players: [])
    private(set) var lastError: String?
    /// Devices watching the running match (host only).
    private(set) var spectators: [String] = []
    /// Set when the host starts the match.
    var pendingStart: NetStart?

    /// The host's match hears about each device that comes to watch.
    var onSpectator: ((String) -> Void)?
    /// The host's match hears about each player who leaves, so a bot takes their soldier over.
    var onPlayerLeft: ((String) -> Void)?
    /// Messages for the running match.
    var onMessage: ((NetMessage, String) -> Void)?
    /// Replaces the radio in tests: receives every outgoing message and its target (nil for everyone), encoded.
    var loopback: ((Data, String?) -> Void)?

    private var peer: MCPeerID?
    private var session: MCSession?
    private var advertiser: MCNearbyServiceAdvertiser?
    private var browser: MCNearbyServiceBrowser?
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    var myID: String { peer?.displayName ?? "" }

    private func makePeer() -> MCPeerID {
        let name = String(AppSettings.shared.playerName.prefix(20))
        let p = MCPeerID(displayName: "\(name)#\(Int.random(in: 1000...9999))")
        peer = p
        let s = MCSession(peer: p, securityIdentity: nil, encryptionPreference: .required)
        s.delegate = self
        session = s
        return p
    }

    // MARK: Hosting

    func host(mode: GameMode, map: MapID, length: MatchLength, difficulty: BotDifficulty, bots: Int) {
        stop()
        let p = makePeer()
        role = .host
        state = .hosting
        lobby = LobbyState(mode: mode.rawValue, map: map.rawValue, length: length.rawValue, difficulty: difficulty.rawValue,
                           botsPerTeam: bots, players: [LobbyPlayer(id: p.displayName, name: AppSettings.shared.playerName, team: .counterTerrorist, ready: true)])
        let a = MCNearbyServiceAdvertiser(peer: p, discoveryInfo: ["mode": mode.rawValue, "map": map.rawValue], serviceType: Self.serviceType)
        a.delegate = self
        a.startAdvertisingPeer()
        advertiser = a
    }

    /// Adds a watching device directly (tests).
    func testAddSpectator(_ id: String) { if !spectators.contains(id) { spectators.append(id) } }

    /// Sets the lobby directly (tests).
    func testSetLobby(_ l: LobbyState) { lobby = l }

    func updateLobby(_ change: (inout LobbyState) -> Void) {
        guard role == .host else { return }
        change(&lobby)
        broadcast(.lobby(lobby), reliable: true)
    }

    func startMatch() {
        guard role == .host else { return }
        // Keep advertising, marked as live, so other devices can come and watch.
        advertiser?.stopAdvertisingPeer()
        if let peer {
            let a = MCNearbyServiceAdvertiser(peer: peer, discoveryInfo: ["mode": lobby.mode, "map": lobby.map, "live": "1"], serviceType: Self.serviceType)
            a.delegate = self
            a.startAdvertisingPeer()
            advertiser = a
        }
        // Each client learns which soldier it drives from the first snapshot.
        let start = NetStart(lobby: lobby, seed: UInt64.random(in: 1...UInt64.max), soldiers: [:])
        broadcast(.start(start), reliable: true)
        pendingStart = start
        state = .playing
    }

    // MARK: Joining

    func browse() {
        stop()
        let p = makePeer()
        role = .client
        state = .browsing
        hosts = []
        let b = MCNearbyServiceBrowser(peer: p, serviceType: Self.serviceType)
        b.delegate = self
        b.startBrowsingForPeers()
        browser = b
    }

    func join(_ host: FoundHost) {
        guard let session else { return }
        state = .joining
        browser?.invitePeer(host.peer, to: session, withContext: nil, timeout: 15)
    }

    func setTeam(_ team: Team) {
        if role == .host {
            updateLobby { l in if let i = l.players.firstIndex(where: { $0.id == myID }) { l.players[i].team = team } }
        } else {
            send(.setTeam(team), reliable: true)
        }
    }

    // MARK: Sending

    func send(_ message: NetMessage, reliable: Bool) {
        if let loopback, let data = try? encoder.encode(message) { loopback(data, nil); return }
        guard let session, !session.connectedPeers.isEmpty, let data = try? encoder.encode(message) else { return }
        try? session.send(data, toPeers: session.connectedPeers, with: reliable ? .reliable : .unreliable)
    }

    func broadcast(_ message: NetMessage, reliable: Bool) { send(message, reliable: reliable) }

    func send(_ message: NetMessage, to id: String, reliable: Bool) {
        if let loopback, let data = try? encoder.encode(message) { loopback(data, id); return }
        guard let session, let target = session.connectedPeers.first(where: { $0.displayName == id }),
              let data = try? encoder.encode(message) else { return }
        try? session.send(data, toPeers: [target], with: reliable ? .reliable : .unreliable)
    }

    func stop() {
        if session != nil { send(.leave, reliable: true) }
        advertiser?.stopAdvertisingPeer()
        browser?.stopBrowsingForPeers()
        session?.disconnect()
        advertiser = nil
        browser = nil
        session = nil
        peer = nil
        role = nil
        state = .idle
        hosts = []
        spectators = []
        pendingStart = nil
        onMessage = nil
        onSpectator = nil
        onPlayerLeft = nil
    }

    // MARK: Receiving

    fileprivate func received(_ data: Data, from id: String) {
        guard let message = try? decoder.decode(NetMessage.self, from: data) else { return }
        switch message {
        case .hello(let name):
            guard role == .host else { break }
            if state == .playing, let start = pendingStart {
                // A late arrival watches: it gets the match setup and, from now on, the snapshots.
                if !spectators.contains(id) { spectators.append(id) }
                var watch = start
                watch.spectate = true
                send(.start(watch), to: id, reliable: true)
                onSpectator?(name)
                break
            }
            updateLobby { l in
                if !l.players.contains(where: { $0.id == id }) {
                    let t = l.players.filter { $0.team == .terrorist }.count
                    let c = l.players.filter { $0.team == .counterTerrorist }.count
                    l.players.append(LobbyPlayer(id: id, name: name, team: t <= c ? .terrorist : .counterTerrorist, ready: true))
                }
            }
        case .setTeam(let team):
            guard role == .host else { break }
            updateLobby { l in if let i = l.players.firstIndex(where: { $0.id == id }) { l.players[i].team = team } }
        case .lobby(let l):
            lobby = l
            if state == .joining { state = .joined }
        case .start(let s):
            lobby = s.lobby
            pendingStart = s
            state = .playing
        case .leave:
            dropped(id)
        default:
            onMessage?(message, id)
        }
    }

    fileprivate func connected(_ id: String) {
        if role == .client {
            state = .joined
            send(.hello(name: AppSettings.shared.playerName), reliable: true)
        }
    }

    fileprivate func dropped(_ id: String) {
        if role == .host {
            spectators.removeAll { $0 == id }
            updateLobby { l in l.players.removeAll { $0.id == id } }
            onPlayerLeft?(id)
        } else if state != .idle {
            lastError = L10n.string("lan.lost")
            stop()
        }
    }

    fileprivate func found(_ peer: MCPeerID, live: Bool) {
        if let i = hosts.firstIndex(where: { $0.peer == peer }) { hosts[i].live = live } else { hosts.append(FoundHost(peer: peer, live: live)) }
    }

    fileprivate func lost(_ peer: MCPeerID) {
        hosts.removeAll { $0.peer == peer }
    }
}

// MARK: - Delegates (called on MultipeerConnectivity's own queues)

extension NetworkService: MCSessionDelegate, MCNearbyServiceAdvertiserDelegate, MCNearbyServiceBrowserDelegate {
    nonisolated func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {
        let id = peerID.displayName
        Task { @MainActor in
            switch state {
            case .connected: NetworkService.shared.connected(id)
            case .notConnected: NetworkService.shared.dropped(id)
            default: break
            }
        }
    }

    nonisolated func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
        let id = peerID.displayName
        Task { @MainActor in NetworkService.shared.received(data, from: id) }
    }

    nonisolated func session(_ session: MCSession, didReceive stream: InputStream, withName streamName: String, fromPeer peerID: MCPeerID) {}
    nonisolated func session(_ session: MCSession, didStartReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, with progress: Progress) {}
    nonisolated func session(_ session: MCSession, didFinishReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, at localURL: URL?, withError error: (any Error)?) {}

    nonisolated func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didReceiveInvitationFromPeer peerID: MCPeerID, withContext context: Data?,
                                invitationHandler: @escaping (Bool, MCSession?) -> Void) {
        nonisolated(unsafe) let handler = invitationHandler
        Task { @MainActor in
            let service = NetworkService.shared
            let full = service.lobby.players.count >= 10
            let watching = service.state == .playing && service.spectators.count < NetworkService.maxSpectators
            handler((!full && service.state == .hosting) || watching, service.session)
        }
    }

    nonisolated func browser(_ browser: MCNearbyServiceBrowser, foundPeer peerID: MCPeerID, withDiscoveryInfo info: [String: String]?) {
        nonisolated(unsafe) let peer = peerID
        let live = info?["live"] == "1"
        Task { @MainActor in NetworkService.shared.found(peer, live: live) }
    }

    nonisolated func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) {
        nonisolated(unsafe) let peer = peerID
        Task { @MainActor in NetworkService.shared.lost(peer) }
    }
}
