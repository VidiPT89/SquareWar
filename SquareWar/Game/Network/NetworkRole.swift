//
//  NetworkRole.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation

/// The part this device plays in a local network match.
enum NetworkRole: Hashable {
    case host
    case client
}

/// A player in the lobby.
struct LobbyPlayer: Codable, Equatable, Identifiable {
    var id: String
    var name: String
    var team: Team
    var ready: Bool
}

/// What the host shows to everyone before the match.
struct LobbyState: Codable, Equatable {
    var mode: String
    var map: String
    var length: String
    var difficulty: String
    var botsPerTeam: Int
    var players: [LobbyPlayer]
}

/// Sent by the host when the match begins.
struct NetStart: Codable, Equatable {
    var lobby: LobbyState
    var seed: UInt64
    /// Peer id → index of the soldier that peer drives on the host.
    var soldiers: [String: Int]
    /// True for a device that joined a running match to watch it.
    var spectate: Bool? = nil
}

/// One client's controls, sent about 30 times a second.
struct NetInput: Codable, Equatable {
    var sequence: UInt32
    var moveX: Float
    var moveY: Float
    var yaw: Float
    var pitch: Float
    var held: [String]
    var pressed: [String]
}

/// A soldier as the host sees it.
struct NetSoldier: Codable, Equatable {
    var id: Int
    var name: String
    var team: Team
    var x: Float, y: Float, z: Float
    var vx: Float, vy: Float, vz: Float
    var yaw: Float
    var pitch: Float
    var crouch: Float
    var alive: Bool
    var weapon: String
    var shots: UInt16
    var helmet: Bool
    var armor: Bool
    var bomb: Bool
    var kills: Int
    var deaths: Int
    var assists: Int
    var score: Int
    var mvps: Int
    /// Round trip to the host in milliseconds (nil for bots and for the host itself).
    var ping: Int? = nil
}

/// The receiving client's own state.
struct NetSelf: Codable, Equatable {
    var soldier: Int
    var health: Float
    var armor: Float
    var helmet: Bool
    var money: Int
    var primary: String?
    var primaryClip: Int
    var primaryReserve: Int
    var pistol: String?
    var pistolClip: Int
    var pistolReserve: Int
    var grenades: [String: Int]
    var slot: Int
    var defuseKit: Bool
    var hasBomb: Bool
    var actionProgress: Float
    var actionIsDefuse: Bool
    var nightVision: Bool? = nil
}

/// The whole match as the host sees it, sent about 20 times a second.
struct NetSnapshot: Codable, Equatable {
    var tick: UInt32
    var phase: String
    var round: Int
    var scoreT: Int
    var scoreCT: Int
    var killsT: Int
    var killsCT: Int
    var timer: Float
    var buyTime: Float
    var bomb: String
    var bombX: Float, bombY: Float, bombZ: Float
    var soldiers: [NetSoldier]
    var you: NetSelf?
    var smokes: [[Float]]
    var grenades: [[Float]]
    var hostages: [[Float]]
    var bannerWinner: Team?
    var bannerReason: String?
    var bannerMVP: String?
    /// King of the Hill: hill index, points of each team and seconds before it moves.
    var hill: [Float]? = nil
    /// Burning ground: x, y, z and age of each fire.
    var fires: [[Float]]? = nil
    /// Capture the flag, per team (attackers first): state (0 home, 1 carried, 2 dropped), x, y, z,
    /// the carrier's soldier id (-1 the host, -2 nobody); then the captures of both teams.
    var flags: [Float]? = nil
    /// Survival: wave, waves cleared, seconds of the break.
    var wave: [Float]? = nil
    /// Escort: the escorted soldier's id (-1 the host) and the seconds held on a site.
    var vip: [Float]? = nil
}

/// Something that happened once.
enum NetEvent: Codable, Equatable {
    case kill(killer: String, victim: String, weapon: String, headshot: Bool, wallbang: Bool)
    case chat(sender: String?, text: String, team: Team)
    case sound(id: String, x: Float, y: Float, z: Float, volume: Float)
    case movement(sound: String, soldier: Int, team: Team, x: Float, y: Float, z: Float, volume: Float, radius: Float)
    case explosion(x: Float, y: Float, z: Float)
    case hit(headshot: Bool, damage: Int)
    case hurt(fromX: Float, fromZ: Float, amount: Float)
    case matchOver(won: Bool, draw: Bool, scoreUs: Int, scoreThem: Int, mvp: String)
}

/// Everything that crosses the network.
enum NetMessage: Codable {
    case hello(name: String)
    case lobby(LobbyState)
    case setTeam(Team)
    case start(NetStart)
    case input(NetInput)
    case buyWeapon(String)
    case buyEquipment(String)
    case radio(String)
    case snapshot(NetSnapshot)
    case event(NetEvent)
    /// Round-trip measurement: the other side answers a ping with the same time as a pong.
    case ping(Double)
    case pong(Double)
    case leave
}


