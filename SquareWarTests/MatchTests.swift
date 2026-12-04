//
//  MatchTests.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Testing
import Foundation
import simd
@testable import SquareWar

struct EconomyTests {
    @Test func lossBonus_growsWithTheStreakAndCaps() {
        #expect(MatchRules.lossBonus(streak: 1) == 1_400)
        #expect(MatchRules.lossBonus(streak: 2) == 1_900)
        #expect(MatchRules.lossBonus(streak: 5) == 3_400)
        #expect(MatchRules.lossBonus(streak: 9) == 3_400)
        #expect(MatchRules.lossBonus(streak: 0) == 1_400)
    }

    @Test func killRewards_dependOnTheWeapon() {
        #expect(MatchRules.killReward(.knife) == 1_500)
        #expect(MatchRules.killReward(.mp5) == 600)
        #expect(MatchRules.killReward(.m3) == 900)
        #expect(MatchRules.killReward(.awp) == 100)
        #expect(MatchRules.killReward(.ak47) == 300)
    }

    @Test func money_isClampedBetweenZeroAndTheMaximum() {
        #expect(MatchRules.clamp(20_000) == 16_000)
        #expect(MatchRules.clamp(-50) == 0)
        #expect(MatchRules.clamp(4_200) == 4_200)
    }

    @Test func bombWin_paysMoreThanAnEliminationWin() {
        #expect(MatchRules.winReward(reason: .bombExploded) > MatchRules.winReward(reason: .eliminated))
    }
}

struct RoundRuleTests {
    private func winner(_ mode: GameMode = .bombDefusal, t: Int = 5, ct: Int = 5, time: Float = 60, planted: Bool = false,
                        exploded: Bool = false, defused: Bool = false, left: Int = 0, rescued: Int = 0) -> (Team, RoundEndReason)? {
        MatchRules.roundWinner(mode: mode, attackersAlive: t, defendersAlive: ct, timeLeft: time, bombPlanted: planted,
                               bombExploded: exploded, bombDefused: defused, hostagesLeft: left, hostagesRescued: rescued)
    }

    @Test func roundGoesOnWhileBothTeamsLive() {
        #expect(winner() == nil)
    }

    @Test func eliminationEndsTheRound() {
        #expect(winner(ct: 0)?.0 == .terrorist)
        #expect(winner(t: 0)?.0 == .counterTerrorist)
    }

    @Test func plantedBombKeepsTheRoundAliveAfterAttackersDie() {
        #expect(winner(t: 0, planted: true) == nil)
        #expect(winner(t: 0, time: 0, planted: true) == nil)
    }

    @Test func bombOutcomesDecideTheRound() {
        #expect(winner(planted: true, exploded: true)! == (.terrorist, .bombExploded))
        #expect(winner(t: 0, planted: true, defused: true)! == (.counterTerrorist, .bombDefused))
    }

    @Test func timeRunsOutForTheAttackers() {
        #expect(winner(time: 0)! == (.counterTerrorist, .timeExpired))
        #expect(winner(.hostageRescue, time: 0, left: 2)! == (.terrorist, .timeExpired))
    }

    @Test func rescuingEveryHostageWins() {
        #expect(winner(.hostageRescue, left: 0, rescued: 3)! == (.counterTerrorist, .hostagesRescued))
        #expect(winner(.hostageRescue, left: 1, rescued: 2) == nil)
    }

    @Test func matchLengths() {
        #expect(MatchLength.short.roundsToWin == 9)
        #expect(MatchLength.long.roundsToWin == 16)
        #expect(MatchLength.long.halftime == 15)
    }
}

struct NavGridTests {
    /// A flat floor with a wall in the middle and a gap at one end.
    private func makeGrid() -> VoxelGrid {
        var g = VoxelGrid(sizeX: 20, sizeY: 6, sizeZ: 20)
        for z in 0..<20 { for x in 0..<20 { g.set(x, 0, z, .stone) } }
        for z in 0..<17 { for y in 1...3 { g.set(10, y, z, .stone) } }
        return g
    }

    @Test func pathGoesAroundTheWall() throws {
        let nav = NavGrid(grid: makeGrid())
        let path = try #require(nav.path(from: Vec3(3.5, 1, 3.5), to: Vec3(16.5, 1, 3.5)))
        #expect(path.count > 10)
        #expect(path.contains { $0.z > 16 })
        #expect(simd_distance(path.last!, Vec3(16.5, 1, 3.5)) < 1)
    }

    @Test func noPathIntoAClosedBox() {
        var g = makeGrid()
        for y in 1...3 { for z in 17..<20 { g.set(10, y, z, .stone) } }
        let nav = NavGrid(grid: g)
        #expect(nav.path(from: Vec3(3.5, 1, 3.5), to: Vec3(16.5, 1, 3.5)) == nil)
    }

    @Test func stepsOfOneBlockAreClimbable() throws {
        var g = makeGrid()
        for z in 0..<20 { for x in 12..<20 { g.set(x, 1, z, .stone) } }
        let nav = NavGrid(grid: g)
        let path = try #require(nav.path(from: Vec3(11.5, 1, 18.5), to: Vec3(15.5, 2, 18.5)))
        #expect(path.last!.y >= 2)
    }

    @Test func laddersLinkFloors() throws {
        var g = VoxelGrid(sizeX: 8, sizeY: 12, sizeZ: 8)
        for z in 0..<8 { for x in 0..<8 { g.set(x, 0, z, .stone); g.set(x, 6, z, .stone) } }
        g.set(4, 6, 4, .air)
        g.set(4, 6, 5, .air)
        for y in 1...6 { g.set(4, y, 3, .stone) }
        for y in 1...6 { g.set(4, y, 4, .ladder) }
        let nav = NavGrid(grid: g)
        let path = try #require(nav.path(from: Vec3(1.5, 1, 1.5), to: Vec3(1.5, 7, 1.5)))
        #expect(path.last!.y > 6)
    }
}

@MainActor
struct MatchSimulationTests {
    private func run(_ session: GameSession, seconds: Float) {
        session.worldDidLoad()
        let steps = Int(seconds * GameConstants.tickRate)
        for _ in 0..<steps { session.tick(GameSession.tick) }
    }

    @Test func botsPlayFullRounds() {
        let world = MapLibrary.make(.sandstoneCitadel)
        let config = GameConfig(mode: .bombDefusal, map: .sandstoneCitadel, team: .attackers, botsPerTeam: 5, difficulty: .normal, length: .short)
        let session = GameSession(config: config, world: world)
        #expect(session.bots.count == 9)
        // The player stays in spawn; the bots must end rounds on their own.
        run(session, seconds: 400)
        #expect(session.match.round > 1)
        let kills = session.bots.map(\.line.kills).reduce(0, +)
        #expect(kills > 0)
        session.shutdown()
    }

    @Test func botsMoveAwayFromSpawn() {
        let world = MapLibrary.make(.sandstoneCitadel)
        let config = GameConfig(mode: .teamDeathmatch, map: .sandstoneCitadel, team: .defenders, botsPerTeam: 3, difficulty: .hard)
        let session = GameSession(config: config, world: world)
        let start = session.bots.map(\.body.position)
        run(session, seconds: 12)
        let moved = zip(start, session.bots.map(\.body.position)).filter { simd_distance($0, $1) > 5 }.count
        #expect(moved >= session.bots.count / 2)
        session.shutdown()
    }

    @Test func breakablesAreRestored() {
        let world = MapLibrary.make(.sandstoneCitadel)
        world.snapshotOriginal()
        var found: BlockPos?
        outer: for y in 0..<world.sizeY { for z in 0..<world.sizeZ { for x in 0..<world.sizeX where world.block(x, y, z).info.hitPoints > 0 {
            found = BlockPos(x, y, z); break outer
        } } }
        guard let p = found else { return }
        let original = world.block(p.x, p.y, p.z)
        world.set(p.x, p.y, p.z, .air)
        world.restoreOriginal()
        #expect(world.block(p.x, p.y, p.z) == original)
    }
}

struct ProgressionTests {
    @Test func levelsNeedMoreXPAsTheyGrow() {
        #expect(Progression.level(forXP: 0).level == 1)
        #expect(Progression.level(forXP: 400).level == 2)
        #expect(Progression.xpForLevel(10) > Progression.xpForLevel(2))
        #expect(Progression.level(forXP: 10_000_000).level == Progression.maxLevel)
    }

    @Test func challengesAreTheSameForTheSameDay() {
        let a = Progression.makeChallenges(seed: "2026-12-2", count: 3, weekly: false)
        let b = Progression.makeChallenges(seed: "2026-12-2", count: 3, weekly: false)
        #expect(a == b)
        #expect(Set(a.map(\.kind)).count == 3)
    }

    @Test func radioMenusHaveFiveLinesEach() {
        for n in 1...3 { #expect(RadioMessage.menu(n).count == 5) }
    }
}

struct MapLayoutTests {
    @Test(arguments: MapID.allCases.filter { $0 != .aimRange })
    func everyMapIsWalkableBetweenItsKeyPoints(_ id: MapID) throws {
        let world = MapLibrary.make(id)
        let nav = try #require(world.nav)
        #expect(world.spawnsT.count >= 5 && world.spawnsCT.count >= 5)
        for spawn in world.spawnsT + world.spawnsCT {
            let x = Int(floor(spawn.position.x)), y = Int(floor(spawn.position.y)), z = Int(floor(spawn.position.z))
            #expect(!world.isSolid(x, y, z) && !world.isSolid(x, y + 1, z), "\(id) spawn blocked at \(spawn.position)")
            #expect(world.isSolid(x, y - 1, z), "\(id) spawn floating at \(spawn.position)")
        }
        let t = world.spawnsT[0].position, ct = world.spawnsCT[0].position
        #expect(nav.path(from: t, to: ct, maxExpanded: 200_000) != nil, "\(id) spawns not connected")
        for site in world.sites {
            #expect(nav.path(from: t, to: site.center, maxExpanded: 200_000) != nil, "\(id) site \(site.label) unreachable for attackers")
            #expect(nav.path(from: ct, to: site.center, maxExpanded: 200_000) != nil, "\(id) site \(site.label) unreachable for defenders")
        }
        for h in world.hostageSpots {
            #expect(nav.path(from: ct, to: h, maxExpanded: 200_000) != nil, "\(id) hostage at \(h) unreachable")
        }
        for spots in world.holdSpots {
            for s in spots { #expect(nav.path(from: ct, to: s.position, maxExpanded: 200_000) != nil, "\(id) hold spot \(s.position) unreachable") }
        }
        for top in world.ladderTops {
            #expect(nav.nearest(to: top) != nil, "\(id) ladder top \(top) has no node")
        }
    }

    @Test func modesOfferOnlyMapsWithWhatTheyNeed() {
        for map in GameMode.bombDefusal.maps { #expect(MapLibrary.make(map).sites.count == 2, "\(map)") }
        for map in GameMode.hostageRescue.maps {
            let w = MapLibrary.make(map)
            #expect(!w.hostageSpots.isEmpty && !w.rescueZones.isEmpty, "\(map)")
        }
    }
}

@MainActor
struct NetworkSyncTests {
    @Test func hostAndClientStayInStep() throws {
        let service = NetworkService.shared
        // A lobby with the host (defenders) and one remote player (attackers).
        let lobby = LobbyState(mode: GameMode.teamDeathmatch.rawValue, map: MapID.pixelArena.rawValue, length: MatchLength.short.rawValue,
                               difficulty: BotDifficulty.easy.rawValue, botsPerTeam: 2,
                               players: [LobbyPlayer(id: service.myID, name: "Host", team: .counterTerrorist, ready: true),
                                         LobbyPlayer(id: "remote#1", name: "Guest", team: .terrorist, ready: true)])
        service.testSetLobby(lobby)
        var toClient: [Data] = []
        service.loopback = { data, target in if target == "remote#1" || target == nil { toClient.append(data) } }
        defer { service.loopback = nil; service.onMessage = nil }

        let host = GameSession(config: GameConfig(mode: .teamDeathmatch, map: .pixelArena, team: .defenders, botsPerTeam: 2,
                                                  difficulty: .easy, network: .host), world: MapLibrary.make(.pixelArena))
        host.worldDidLoad()
        let remote = try #require(host.bots.firstIndex { $0.remotePeer == "remote#1" })
        #expect(host.bots[remote].team == .terrorist && host.bots[remote].name == "Guest")

        let client = GameSession(config: GameConfig(mode: .teamDeathmatch, map: .pixelArena, team: .attackers, botsPerTeam: 2,
                                                    difficulty: .easy, network: .client), world: MapLibrary.make(.pixelArena))
        client.worldDidLoad()
        let decoder = JSONDecoder()

        // The guest walks forward for two seconds.
        let start = host.bots[remote].body.position
        for step in 0..<128 {
            let input = NetInput(sequence: UInt32(step + 1), moveX: 0, moveY: 1, yaw: host.bots[remote].yaw, pitch: 0, held: [], pressed: [])
            host.receive(.input(input), from: "remote#1")
            host.tick(GameSession.tick)
            host.hostBroadcast(GameSession.tick)
            for data in toClient { if let m = try? decoder.decode(NetMessage.self, from: data) { client.receive(m, from: "host") } }
            toClient.removeAll()
        }
        let moved = simd_distance(start, host.bots[remote].body.position)
        #expect(moved > 5, "remote soldier did not move: \(moved)")
        #expect(client.mySoldier == remote)
        #expect(client.bots.count == host.bots.count, "client mirrors every other soldier")
        // The client sees the host player where the host is.
        let hostName = AppSettings.shared.playerName
        let mirror = try #require(client.bots.firstIndex { $0.name == hostName && $0.team == .counterTerrorist })
        #expect(simd_distance(client.netTargets[mirror], host.body.position) < 0.5)
        host.shutdown()
        client.shutdown()
    }

    @Test(arguments: [GameMode.kingOfTheHill, .freeForAll, .wingman])
    func newModesReachTheClient(_ mode: GameMode) throws {
        let service = NetworkService.shared
        let map: MapID = mode == .wingman ? .sandstoneCitadel : .pixelArena
        let lobby = LobbyState(mode: mode.rawValue, map: map.rawValue, length: MatchLength.short.rawValue,
                               difficulty: BotDifficulty.easy.rawValue, botsPerTeam: 2,
                               players: [LobbyPlayer(id: service.myID, name: "Host", team: .counterTerrorist, ready: true),
                                         LobbyPlayer(id: "remote#1", name: "Guest", team: .terrorist, ready: true)])
        service.testSetLobby(lobby)
        var toClient: [Data] = []
        service.loopback = { data, target in if target == "remote#1" || target == nil { toClient.append(data) } }
        defer { service.loopback = nil; service.onMessage = nil }
        let host = GameSession(config: GameConfig(mode: mode, map: map, team: .defenders, botsPerTeam: 2, difficulty: .easy, network: .host),
                               world: MapLibrary.make(map))
        host.worldDidLoad()
        let client = GameSession(config: GameConfig(mode: mode, map: map, team: .attackers, botsPerTeam: 2, difficulty: .easy, network: .client),
                                 world: MapLibrary.make(map))
        client.worldDidLoad()
        let decoder = JSONDecoder()
        for _ in 0..<128 {
            if mode == .kingOfTheHill { host.body.position = host.activeHill.center }
            host.tick(GameSession.tick)
            host.hostBroadcast(GameSession.tick)
            for data in toClient { if let m = try? decoder.decode(NetMessage.self, from: data) { client.receive(m, from: "host") } }
            toClient.removeAll()
        }
        #expect(client.bots.count == host.bots.count)
        switch mode {
        case .kingOfTheHill:
            #expect((client.match.hillPoints[.counterTerrorist] ?? 0) > 0)
            #expect(abs((client.match.hillPoints[.counterTerrorist] ?? 0) - (host.match.hillPoints[.counterTerrorist] ?? 0)) < 0.5)
            #expect(client.hillIndex == host.hillIndex)
        case .freeForAll:
            for i in client.bots.indices { #expect(client.hostile(.player, .bot(i))) }
        default:
            #expect(client.world.sites.count == 1 && host.world.sites.count == 1)
        }
        host.shutdown()
        client.shutdown()
    }
}

@MainActor
struct BotTacticsTests {
    /// Plays bot-only rounds on a map (the player is a defender who stays dead) and counts how rounds end.
    private func reasons(_ map: MapID, seconds: Float) -> (reasons: [RoundEndReason: Int], plants: Int) {
        let session = GameSession(config: GameConfig(mode: .bombDefusal, map: map, team: .defenders, botsPerTeam: 5, difficulty: .normal, length: .long, seed: 17),
                                  world: MapLibrary.make(map))
        session.worldDidLoad()
        var out: [RoundEndReason: Int] = [:]
        var plants = 0
        var lastRound = -1
        var planted = false
        for _ in 0..<Int(seconds * GameConstants.tickRate) {
            if !session.dead { session.damagePlayer(500, from: session.body.position, attacker: nil, weapon: .knife) }
            session.tick(GameSession.tick)
            if session.bomb.isPlanted && !planted { plants += 1 }
            planted = session.bomb.isPlanted
            if session.match.phase == .ended && lastRound != session.match.round {
                if let r = session.match.lastReason { out[r, default: 0] += 1 }
                lastRound = session.match.round
            }
        }
        session.shutdown()
        return (out, plants)
    }

    @Test(arguments: [MapID.sandstoneCitadel, .frostbyteStation, .harbor17, .jungleRuins,
                      .metroLine, .millbrookVillage, .reactorPlant, .skylineRooftops])
    func attackersPlayForTheBomb(_ map: MapID) {
        let r = reasons(map, seconds: 420)
        let rounds = r.reasons.values.reduce(0, +)
        print("[tactics] \(map.rawValue): \(rounds) rounds, \(r.plants) plants, \(r.reasons.map { "\($0.key)=\($0.value)" }.sorted().joined(separator: " "))")
        #expect(rounds >= 4)
        // Attackers should get the bomb down in a fair share of rounds, and rounds should rarely run out the clock.
        #expect(Double(r.plants) >= Double(rounds) * 0.25)
        #expect(Double(r.reasons[.timeExpired] ?? 0) <= Double(rounds) * 0.3)
    }
}

@MainActor
struct RouteTests {
    /// Counts clearly different ways from a spawn to a point: after each route is found, the cells
    /// around its middle (away from the spawn and the target) are closed and the search runs again.
    private func routes(_ nav: NavGrid, from a: Vec3, to b: Vec3, wanted: Int = 3) -> Int {
        var avoid = Set<Int>()
        var found = 0
        for _ in 0..<wanted {
            guard let path = nav.path(from: a, to: b, maxExpanded: 200_000, avoid: avoid) else { break }
            found += 1
            for p in path where simd_distance(p, a) > 12 && simd_distance(p, b) > 9 {
                for dz in -2...2 { for dx in -2...2 { for dy in -2...2 {
                    if let n = nav.node(at: Int(floor(p.x)) + dx, Int(floor(p.y)) + dy, Int(floor(p.z)) + dz) { avoid.insert(n) }
                } } }
            }
        }
        return found
    }

    @Test(arguments: [MapID.sandstoneCitadel, .frostbyteStation, .harbor17, .jungleRuins])
    func everySiteHasThreeRoutes(_ map: MapID) throws {
        let world = MapLibrary.make(map)
        let nav = try #require(world.nav)
        for spawns in [world.spawnsT, world.spawnsCT] {
            let start = try #require(spawns.first).position
            for site in world.sites {
                let n = routes(nav, from: start, to: site.center)
                #expect(n >= 3, "\(map.rawValue): only \(n) route(s) from spawn \(start) to site \(site.label)")
            }
        }
    }

    @Test func rescueZoneHasThreeRoutes() throws {
        let world = MapLibrary.make(.blocktownOffice)
        let nav = try #require(world.nav)
        let start = try #require(world.spawnsCT.first).position
        for h in world.hostageSpots {
            let n = routes(nav, from: start, to: h)
            #expect(n >= 3, "blocktownOffice: only \(n) route(s) to hostage at \(h)")
        }
    }
}

@MainActor
struct NewModeTests {
    private func run(_ session: GameSession, seconds: Float) {
        session.worldDidLoad()
        let steps = Int(seconds * GameConstants.tickRate)
        for _ in 0..<steps { session.tick(GameSession.tick) }
    }

    @Test func wingmanIsTwoAgainstTwoOnOneSite() {
        let config = GameConfig(mode: .wingman, map: .sandstoneCitadel, team: .attackers, botsPerTeam: 5, difficulty: .normal, length: .short)
        let session = GameSession(config: config, world: MapLibrary.make(.sandstoneCitadel))
        #expect(session.bots.count == 3)
        #expect(session.world.sites.count == 1)
        #expect(session.maxRounds == 12)
        #expect(session.match.roundTimeLeft == MatchRules.wingmanRoundTime)
        run(session, seconds: 200)
        #expect(session.match.round > 1)
        session.shutdown()
    }

    @Test func enemySoundsShowAroundTheCrosshairWhenAsked() throws {
        let settings = AppSettings.shared
        let before = settings.visualSounds
        defer { settings.visualSounds = before }
        let session = GameSession(config: GameConfig(mode: .teamDeathmatch, map: .pixelArena, team: .defenders, botsPerTeam: 2, difficulty: .normal),
                                  world: MapLibrary.make(.pixelArena))
        let enemy = try #require(session.bots.indices.first { session.hostile(.player, .bot($0)) })
        let friend = session.bots.indices.first { !session.hostile(.player, .bot($0)) }
        session.yaw = 0
        let ahead = session.body.position + Vec3(0, 0, -6)
        settings.visualSounds = false
        session.noise(at: ahead, radius: 45, from: .bot(enemy))
        #expect(session.currentSoundCues().isEmpty)
        settings.visualSounds = true
        session.noise(at: ahead, radius: 45, from: .bot(enemy))
        if let friend { session.noise(at: ahead, radius: 45, from: .bot(friend)) }
        let cues = session.currentSoundCues()
        #expect(cues.count == 1)
        #expect(cues.first?.kind == SoundCue.Kind.shot)
        #expect(abs(cues.first?.angle ?? 9) < 0.1)
        // A step to the right reads as a step, a quarter turn clockwise.
        session.noise(at: session.body.position + Vec3(5, 0, 0), radius: 18, from: .bot(enemy))
        let step = session.currentSoundCues().first
        #expect(step?.kind == SoundCue.Kind.step)
        #expect(abs((step?.angle ?? 0) - .pi / 2) < 0.1)
        session.shutdown()
    }

    @Test func freeForAllMakesEveryoneAnEnemy() {
        let config = GameConfig(mode: .freeForAll, map: .pixelArena, team: .auto, botsPerTeam: 3, difficulty: .normal)
        let session = GameSession(config: config, world: MapLibrary.make(.pixelArena))
        #expect(session.bots.count == 5)
        for i in session.bots.indices {
            #expect(session.hostile(.player, .bot(i)))
            for j in session.bots.indices where j != i { #expect(session.hostile(.bot(i), .bot(j))) }
        }
        #expect(!session.hostile(.player, .player))
        run(session, seconds: 60)
        #expect(session.bots.map(\.line.kills).reduce(0, +) > 0)
        #expect(session.bots.allSatisfy { $0.line.kills >= 0 })
        session.shutdown()
    }

    @Test func hillScoresOnlyForATeamAlone() {
        let config = GameConfig(mode: .kingOfTheHill, map: .pixelArena, team: .defenders, botsPerTeam: 1, difficulty: .normal)
        let session = GameSession(config: config, world: MapLibrary.make(.pixelArena))
        session.worldDidLoad()
        let hill = session.activeHill
        session.body.position = hill.center
        session.bots[0].body.position = Vec3(2, hill.center.y, 2)
        session.updateHill(1)
        #expect((session.match.hillPoints[session.playerTeam] ?? 0) >= 1)
        let before = session.match.hillPoints[session.playerTeam] ?? 0
        session.bots[0].body.position = hill.center + Vec3(1, 0, 0)
        session.updateHill(1)
        #expect(session.match.hillPoints[session.playerTeam] == before)
        #expect(session.hillHolders().count == 2)
        session.shutdown()
    }

    @Test func botsGoForTheHill() {
        let config = GameConfig(mode: .kingOfTheHill, map: .pixelArena, team: .defenders, botsPerTeam: 3, difficulty: .normal)
        let session = GameSession(config: config, world: MapLibrary.make(.pixelArena))
        session.worldDidLoad()
        // Over 50 seconds, count the bots that stood on the hill at least once.
        var reached: Set<Int> = []
        for step in 0..<Int(50 * GameConstants.tickRate) {
            session.tick(GameSession.tick)
            if step % 16 == 0 {
                for (i, b) in session.bots.enumerated() where b.alive && session.isOnHill(b.body.position) { reached.insert(i) }
            }
        }
        print("[hill] \(reached.count) of \(session.bots.count) bots reached the hill, points \(session.match.hillPoints)")
        #expect(reached.count >= session.bots.count / 2)
        session.shutdown()
    }

    @Test func changingTeamKeepsTheTeamsEven() {
        let config = GameConfig(mode: .teamDeathmatch, map: .pixelArena, team: .attackers, botsPerTeam: 3, difficulty: .normal)
        let session = GameSession(config: config, world: MapLibrary.make(.pixelArena))
        session.worldDidLoad()
        #expect(session.canChangeTeam)
        session.changeTeam()
        #expect(session.playerTeam == .counterTerrorist)
        #expect(session.bots.filter { $0.team == .counterTerrorist }.count == 2)
        #expect(session.bots.filter { $0.team == .terrorist }.count == 3)
        #expect(session.match.squadTeam[0] == .counterTerrorist)
        session.shutdown()
    }
}

@MainActor
struct ObjectiveModeTests {
    private func tick(_ session: GameSession, seconds: Float) {
        for _ in 0..<Int(seconds * GameConstants.tickRate) { session.tick(GameSession.tick) }
    }

    @Test func incendiaryBurnsAndSmokePutsItOut() {
        let session = GameSession(config: GameConfig(mode: .freeTraining, map: .pixelArena), world: MapLibrary.make(.pixelArena))
        session.worldDidLoad()
        session.spawnProtection = 0
        let feet = session.body.position
        session.projectiles.append(GrenadeProjectile(kind: .incendiary, position: feet + Vec3(0, 0.6, 0), velocity: .zero, fuse: 2))
        tick(session, seconds: 1.5)
        #expect(session.fires.count == 1)
        #expect(session.health < 100, "standing in the fire hurts")
        session.projectiles.append(GrenadeProjectile(kind: .smokeGrenade, position: feet + Vec3(0, 0.6, 0), velocity: .zero, fuse: 3))
        tick(session, seconds: 2)
        #expect(session.fires.isEmpty, "smoke puts the fire out")
        session.shutdown()
    }

    @Test func decoyDrawsEnemiesWithFakeShots() throws {
        let config = GameConfig(mode: .teamDeathmatch, map: .pixelArena, team: .defenders, botsPerTeam: 3, difficulty: .normal)
        let session = GameSession(config: config, world: MapLibrary.make(.pixelArena))
        session.worldDidLoad()
        let spot = try #require(session.world.spawnsT.first).position + Vec3(0, 0.5, 0)
        var g = GrenadeProjectile(kind: .decoy, position: spot, velocity: .zero, fuse: 3)
        g.owner = .player
        session.projectiles.append(g)
        // Other shots overwrite what a bot heard last, so watch the whole time.
        var heard = false
        for _ in 0..<Int(3 * GameConstants.tickRate) {
            session.tick(GameSession.tick)
            if session.bots.contains(where: { $0.team == .terrorist && ($0.heardPosition.map { simd_distance($0, spot) < 2 } ?? false) }) { heard = true }
        }
        #expect(session.decoys.count == 1)
        #expect(heard, "enemies heard the decoy")
        session.shutdown()
    }

    @Test func playerCapturesTheFlag() {
        let config = GameConfig(mode: .captureTheFlag, map: .pixelArena, team: .defenders, botsPerTeam: 2, difficulty: .beginner)
        let session = GameSession(config: config, world: MapLibrary.make(.pixelArena))
        session.worldDidLoad()
        let enemy = session.playerTeam.opposite
        session.body.position = session.flagBase(enemy)
        tick(session, seconds: 0.1)
        #expect(session.flags[enemy] == .carried(.player))
        session.body.position = session.flagBase(session.playerTeam)
        tick(session, seconds: 0.1)
        #expect(session.match.flagCaptures[session.playerTeam] == 1)
        #expect(session.flags[enemy] == .atBase)
        session.shutdown()
    }

    @Test func botsPlayForTheFlag() {
        let config = GameConfig(mode: .captureTheFlag, map: .pixelArena, team: .defenders, botsPerTeam: 4, difficulty: .normal, seed: 17)
        let session = GameSession(config: config, world: MapLibrary.make(.pixelArena))
        session.worldDidLoad()
        var taken = false
        for _ in 0..<Int(120 * GameConstants.tickRate) {
            session.tick(GameSession.tick)
            if session.flags.values.contains(where: { $0 != .atBase }) { taken = true }
        }
        let captures = session.match.flagCaptures.values.reduce(0, +)
        print("[flag] taken \(taken), captures \(captures)")
        #expect(taken, "bots should take a flag within two minutes")
        session.shutdown()
    }

    @Test func survivalWavesComeAndGo() {
        let config = GameConfig(mode: .survival, map: .pixelArena, team: .auto, botsPerTeam: 3, difficulty: .hard)
        let session = GameSession(config: config, world: MapLibrary.make(.pixelArena))
        session.worldDidLoad()
        #expect(session.bots.count == 2, "only the squad before the first wave")
        #expect(session.canBuyNow)
        let squad = session.bots.map(\.name)
        tick(session, seconds: MatchRules.survivalFirstBreak + 0.5)
        #expect(session.match.wave == 1)
        let enemies = session.bots.indices.filter { session.bots[$0].team != session.playerTeam }
        #expect(enemies.count == 4)
        #expect(enemies.allSatisfy { session.bots[$0].difficulty == .beginner })
        #expect(!session.canBuyNow)
        let money = session.money
        for i in enemies {
            session.damageBot(i, zone: .head, amount: 500, weapon: .ak47, attacker: .player, direction: Vec3(0, 0, 1), point: session.bots[i].body.position, wallbang: false)
        }
        tick(session, seconds: 0.2)
        #expect(session.match.wavesCleared == 1)
        #expect(session.money > money)
        #expect(session.canBuyNow)
        tick(session, seconds: MatchRules.survivalBreak + 0.5)
        #expect(session.match.wave == 2)
        #expect(Array(session.bots.prefix(2).map(\.name)) == squad, "the squad keeps its places")
        session.shutdown()
    }
}

@MainActor
struct MatchRuleTests {
    @Test func drawGoesToOvertimeWithFullMoney() {
        let config = GameConfig(mode: .bombDefusal, map: .sandstoneCitadel, team: .attackers, botsPerTeam: 2, difficulty: .normal, length: .short)
        let session = GameSession(config: config, world: MapLibrary.make(.sandstoneCitadel))
        session.worldDidLoad()
        session.match.round = session.maxRounds
        session.match.switchedSides = true
        session.match.squadScore = [7, 8]
        session.endRound(winner: session.match.squadTeam[0], reason: .eliminated)
        #expect(session.match.phase == .ended, "8 to 8 is not the end")
        #expect(session.match.overtime == 1)
        #expect(session.winTarget == session.roundsToWin + MatchRules.overtimeHalf)
        let teamBefore = session.playerTeam
        session.match.phaseTimer = 0
        session.tick(GameSession.tick)
        #expect(session.match.round == session.maxRounds + 1)
        #expect(session.playerTeam != teamBefore, "overtime starts with a side switch")
        #expect(session.money >= MatchRules.overtimeMoney - 1)
        session.match.squadScore = [11, 9]
        session.endRound(winner: session.match.squadTeam[0], reason: .eliminated)
        #expect(session.match.phase == .matchOver, "first to 12 wins the first overtime")
        session.shutdown()
    }

    @Test func friendlyFireIsOptionalAndHalved() throws {
        let settings = AppSettings.shared
        let saved = settings.friendlyFire
        defer { settings.friendlyFire = saved }
        let config = GameConfig(mode: .teamDeathmatch, map: .pixelArena, team: .defenders, botsPerTeam: 2, difficulty: .normal)
        let session = GameSession(config: config, world: MapLibrary.make(.pixelArena))
        session.worldDidLoad()
        let mate = try #require(session.bots.indices.first { !session.hostile(.player, .bot($0)) })
        func shootMate() -> Float {
            session.bots[mate].alive = true
            session.bots[mate].health = 100
            session.bots[mate].armor = 0
            session.bots[mate].spawnProtection = 0
            let eye = session.body.eyePosition
            session.bots[mate].body.position = eye + Vec3(0, -1.5, -3)
            session.fireBullet(origin: eye, direction: simd_normalize(Vec3(0, -0.4, -3)), spec: WeaponID.ak47.spec, tracer: false)
            return 100 - session.bots[mate].health
        }
        settings.friendlyFire = false
        #expect(shootMate() == 0, "teammates are safe by default")
        settings.friendlyFire = true
        let dealt = shootMate()
        #expect(dealt > 0, "friendly fire hurts")
        #expect(dealt <= WeaponID.ak47.spec.damage * 4 * MatchRules.friendlyFireScale + 0.5, "at half strength")
        session.shutdown()
    }

    @Test func compassNamesTheSites() {
        let config = GameConfig(mode: .bombDefusal, map: .sandstoneCitadel, team: .attackers, botsPerTeam: 1, difficulty: .normal)
        let session = GameSession(config: config, world: MapLibrary.make(.sandstoneCitadel))
        session.worldDidLoad()
        let marks = session.compassMarks()
        #expect(Set(marks.map(\.label)) == Set(session.world.sites.map(\.label)))
        session.shutdown()
    }
}

@MainActor
struct EscortTests {
    private func tick(_ session: GameSession, seconds: Float) {
        for _ in 0..<Int(seconds * GameConstants.tickRate) { session.tick(GameSession.tick) }
    }

    @Test func escortedPlayerHasOnlyAPistolAndWinsAtTheSite() throws {
        let config = GameConfig(mode: .escort, map: .sandstoneCitadel, team: .attackers, botsPerTeam: 2, difficulty: .beginner)
        let session = GameSession(config: config, world: MapLibrary.make(.sandstoneCitadel))
        session.worldDidLoad()
        #expect(session.vip == .player, "the player is escorted first")
        #expect(session.slots[1] == nil)
        #expect(session.helmet && session.armor == 100)
        #expect(!session.vipMayBuy(.ak47, by: .player))
        #expect(session.vipMayBuy(.deagle, by: .player))
        tick(session, seconds: MatchRules.freezeTime + 0.5)
        let site = try #require(session.world.sites.first)
        session.body.position = site.center
        session.spawnProtection = 99
        tick(session, seconds: 1)
        #expect(session.match.phase == .live, "one second on the site is not enough")
        #expect(session.vipExtract > 0.5)
        tick(session, seconds: MatchRules.vipExtractTime)
        #expect(session.match.lastReason == .vipEscaped)
        #expect(session.match.lastWinner == .terrorist)
        session.shutdown()
    }

    @Test func defendersWinWhenTheEscortedSoldierFalls() {
        let config = GameConfig(mode: .escort, map: .harbor17, team: .defenders, botsPerTeam: 3, difficulty: .normal)
        let session = GameSession(config: config, world: MapLibrary.make(.harbor17))
        session.worldDidLoad()
        guard case .bot(let i)? = session.vip else { Issue.record("a bot is escorted"); return }
        #expect(session.bots[i].primary == nil)
        tick(session, seconds: MatchRules.freezeTime + 0.5)
        session.bots[i].spawnProtection = 0
        session.damageBot(i, zone: .head, amount: 500, weapon: .ak47, attacker: .player, direction: Vec3(0, 0, 1), point: session.bots[i].body.position, wallbang: false)
        tick(session, seconds: 0.2)
        #expect(session.match.lastReason == .vipDown)
        #expect(session.match.lastWinner == .counterTerrorist)
        session.shutdown()
    }

    @Test func botsPlayEscortRounds() {
        let config = GameConfig(mode: .escort, map: .sandstoneCitadel, team: .attackers, botsPerTeam: 4, difficulty: .normal)
        let session = GameSession(config: config, world: MapLibrary.make(.sandstoneCitadel))
        session.worldDidLoad()
        session.dead = true
        var reasons: [RoundEndReason] = []
        var lastRound = 0
        for _ in 0..<Int(400 * GameConstants.tickRate) {
            session.tick(GameSession.tick)
            if session.match.phase == .ended, session.match.round != lastRound, let r = session.match.lastReason {
                lastRound = session.match.round
                reasons.append(r)
            }
            if reasons.count >= 4 || session.match.phase == .matchOver { break }
        }
        print("[escort] reasons \(reasons.map(\.rawValue))")
        #expect(reasons.count >= 3, "rounds finish")
        #expect(reasons.contains(.vipEscaped) || reasons.contains(.vipDown), "the escorted soldier decides some rounds")
        session.shutdown()
    }
}

@MainActor
struct CampaignTests {
    @Test func everyChapterIsPlayable() {
        for chapter in CampaignChapter.allCases {
            let config = chapter.config()
            #expect(chapter.mode.maps.contains(chapter.map), "\(chapter) plays on a map of its mode")
            #expect(config.team == .defenders, "the player is always the Sentinel Force")
            #expect(chapter.goals.count == 2)
        }
        #expect(CampaignChapter.firstContact.config(level: .recruit).difficulty == .beginner, "never below beginner")
        #expect(CampaignChapter.finalSquare.config(level: .elite).difficulty == .expert, "never above expert")
        #expect(CampaignChapter.harborLockdown.config(level: .elite).difficulty == .hard)
    }

    @Test func chapterIsShortAndScoresStars() {
        let chapter = CampaignChapter.desertStrike
        let session = GameSession(config: chapter.config(), world: MapLibrary.make(chapter.map))
        session.worldDidLoad()
        #expect(session.maxRounds == 6)
        #expect(session.roundsToWin == 4)
        session.playerLine.kills = 9
        session.campaignTally.headshots = 1
        session.finishMatch(winner: session.playerTeam, reason: .eliminated)
        let result = session.hud.matchResult
        #expect(result?.campaignStars == 2, "won and took down 8, but only 1 headshot of 3")
        #expect(result?.campaignLines.count == 3)
        #expect(result?.outroKey == chapter.outroKey)
        #expect(Progression.shared.chapterStars(chapter) >= 2)
        #expect(Progression.shared.chapterUnlocked(.frozenEcho))
        session.shutdown()
    }

    @Test func campaignSurvivalHoldsSixWaves() {
        let chapter = CampaignChapter.blackReactor
        let session = GameSession(config: chapter.config(), world: MapLibrary.make(chapter.map))
        #expect(session.survivalTarget == 6)
        session.shutdown()
    }
}

@MainActor
struct SpectatorTests {
    @Test func aLateDeviceWatchesEveryone() throws {
        let service = NetworkService.shared
        let lobby = LobbyState(mode: GameMode.teamDeathmatch.rawValue, map: MapID.pixelArena.rawValue, length: MatchLength.short.rawValue,
                               difficulty: BotDifficulty.easy.rawValue, botsPerTeam: 2,
                               players: [LobbyPlayer(id: service.myID, name: "Host", team: .counterTerrorist, ready: true)])
        service.testSetLobby(lobby)
        service.testAddSpectator("watcher#1")
        var toWatcher: [Data] = []
        service.loopback = { data, target in if target == "watcher#1" || target == nil { toWatcher.append(data) } }
        defer { service.loopback = nil; service.onMessage = nil; service.stop() }

        let host = GameSession(config: GameConfig(mode: .teamDeathmatch, map: .pixelArena, team: .defenders, botsPerTeam: 2,
                                                  difficulty: .easy, network: .host), world: MapLibrary.make(.pixelArena))
        host.worldDidLoad()
        let watcher = GameSession(config: GameConfig(mode: .teamDeathmatch, map: .pixelArena, team: .defenders, botsPerTeam: 2,
                                                     difficulty: .easy, network: .client, spectator: true), world: MapLibrary.make(.pixelArena))
        watcher.worldDidLoad()
        #expect(watcher.dead, "a spectator has no soldier")
        let decoder = JSONDecoder()
        for _ in 0..<64 {
            host.tick(GameSession.tick)
            host.hostBroadcast(GameSession.tick)
            for data in toWatcher { if let m = try? decoder.decode(NetMessage.self, from: data) { watcher.receive(m, from: "host") } }
            toWatcher.removeAll()
        }
        #expect(watcher.mySoldier == nil)
        #expect(watcher.bots.count == host.bots.count + 1, "the host's own soldier is watched too")
        watcher.updateSpectatorCamera()
        #expect(watcher.spectating != nil)
        host.shutdown()
        watcher.shutdown()
    }
}

@MainActor
struct MapEditorTests {
    @Test func blocksSurviveEncoding() {
        var map = CustomMap.blank(name: "Test")
        var blocks = map.blocks
        blocks[CustomMap.index(10, 5, 10)] = Block.brick.rawValue
        blocks[CustomMap.index(63, 23, 63)] = Block.glass.rawValue
        map.cells = CustomMap.encode(blocks)
        #expect(map.blocks == blocks)
        #expect(map.cells.count < blocks.count / 20, "a mostly empty map packs small")
    }

    @Test func aBlankMapIsPlayable() throws {
        let world = CustomMap.blank(name: "Field").makeWorld()
        #expect(world.spawnsT.count == 5 && world.spawnsCT.count == 5)
        let nav = try #require(world.nav)
        #expect(nav.path(from: world.spawnsT[0].position, to: world.spawnsCT[0].position, maxExpanded: 200_000) != nil)
        #expect(world.sites.isEmpty)
    }

    @Test func editingPlacesAndRemovesBlocks() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("editor-\(UUID().uuidString)")
        let store = CustomMapStore.shared
        store.folderOverride = folder
        defer { store.folderOverride = nil; store.reload(); try? FileManager.default.removeItem(at: folder) }
        let map = store.create(name: "Edit test")
        let session = GameSession(config: GameConfig(mode: .freeTraining, map: .pixelArena, customMap: map.id, editing: true), world: map.makeWorld())
        session.worldDidLoad()
        // Look straight down at the grass.
        session.body.position = Vec3(20.5, Float(CustomMap.ground + 2), 20.5)
        session.pitch = -1.5
        let target = try #require(session.editorTarget())
        #expect(target.block.y == CustomMap.ground - 1)
        session.editor.toolIndex = EditorTool.all.firstIndex(of: .block(.brick)) ?? 0
        session.pendingPressed = [.aim]
        session.updateEditor(GameSession.tick)
        #expect(session.world.block(20, CustomMap.ground, 20) == .brick)
        session.pendingPressed = [.fire]
        session.editor.cooldown = 0
        session.updateEditor(GameSession.tick)
        #expect(session.world.block(20, CustomMap.ground, 20) == .air)
        session.editor.toolIndex = EditorTool.all.firstIndex(of: .site(0)) ?? 0
        session.pendingPressed = [.aim]
        session.updateEditor(GameSession.tick)
        session.saveEditedMap()
        store.reload()
        #expect(store.map(map.id)?.siteA != nil)
        session.shutdown()
    }

    @Test func boxesFillAndUndo() throws {
        let map = CustomMap.blank(name: "Box")
        let session = GameSession(config: GameConfig(mode: .freeTraining, map: .pixelArena, customMap: map.id, editing: true), world: map.makeWorld())
        session.worldDidLoad()
        let g = CustomMap.ground
        session.applyBox(from: BlockPos(10, g, 10), to: BlockPos(13, g + 2, 12), block: .stone)
        #expect(session.world.block(10, g, 10) == .stone && session.world.block(13, g + 2, 12) == .stone)
        session.editorUndo()
        #expect(session.world.block(10, g, 10) == .air && session.world.block(13, g + 2, 12) == .air)
        // Bedrock can never be cleared.
        session.applyBox(from: BlockPos(0, 0, 0), to: BlockPos(3, g - 1, 3), block: .air)
        #expect(session.world.block(1, 0, 1) == .bedrock)
        session.shutdown()
    }

    @Test func sharedMapsComeInAsNewMaps() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("import-\(UUID().uuidString)")
        let store = CustomMapStore.shared
        store.folderOverride = folder
        defer { store.folderOverride = nil; store.reload(); try? FileManager.default.removeItem(at: folder) }
        let original = store.create(name: "Sent")
        let file = try #require(store.shareFile(for: original))
        let imported = try #require(store.importMap(from: Data(contentsOf: file)))
        #expect(imported.id != original.id && imported.name == "Sent")
        #expect(store.maps.count == 2)
        #expect(store.importMap(from: Data("not a map".utf8)) == nil)
    }
}

@MainActor
@Suite(.serialized)
struct TacticalFeedbackTests {
    @Test func purchaseRulesRejectDeadPlayersAndOwnedEquipment() {
        let session = GameSession(config: GameConfig(mode: .freeTraining, map: .pixelArena), world: MapLibrary.make(.pixelArena))
        defer { session.shutdown() }
        session.armor = 0
        session.buyOpen = true
        #expect(session.buy(Equipment.kevlarHelmet))
        #expect(session.hud.armor == 100 && session.hud.helmet)
        #expect(session.hud.purchaseIssues[Equipment.kevlarHelmet.rawValue] == "buy.owned")
        #expect(session.purchaseIssue(Equipment.kevlarHelmet) == "buy.owned")
        #expect(!session.buy(Equipment.kevlarHelmet))
        session.dead = true
        #expect(!session.canBuyNow)
        #expect(!session.buy(WeaponID.ak47))
    }

    @Test func hostEnforcesGrenadeCapsAndEquipmentOwnership() throws {
        let session = GameSession(config: GameConfig(mode: .bombDefusal, map: .sandstoneCitadel, team: .attackers,
                                                     botsPerTeam: 2, network: .host), world: MapLibrary.make(.sandstoneCitadel))
        defer { session.shutdown() }
        let i = try #require(session.bots.indices.first { session.bots[$0].team == .counterTerrorist })
        session.bots[i].remotePeer = "test-buyer"
        session.bots[i].money = 16000
        session.bots[i].grenades = [:]
        session.bots[i].armor = 0
        session.bots[i].helmet = false
        session.receive(.buyEquipment(Equipment.kevlarHelmet.rawValue), from: "test-buyer")
        let afterArmor = session.bots[i].money
        #expect(afterArmor == 15000)
        session.receive(.buyEquipment(Equipment.kevlarHelmet.rawValue), from: "test-buyer")
        #expect(session.bots[i].money == afterArmor)
        for _ in 0..<3 { session.receive(.buyWeapon(WeaponID.flashbang.rawValue), from: "test-buyer") }
        #expect(session.bots[i].grenades[.flashbang] == WeaponID.flashbang.grenadeCap)
        #expect(session.bots[i].money == afterArmor - WeaponID.flashbang.spec.price * WeaponID.flashbang.grenadeCap)
        session.receive(.buyEquipment(Equipment.nightVision.rawValue), from: "test-buyer")
        #expect(session.bots[i].hasNightVision)
        let paid = session.bots[i].money
        session.bots[i].body.position = Vec3(-100, 2, -100)
        session.receive(.buyWeapon(WeaponID.m4a1.rawValue), from: "test-buyer")
        #expect(session.bots[i].money == paid)
    }

    @Test func networkMovementCuesIgnoreOwnPredictionAndRespectRange() {
        let settings = AppSettings.shared
        let before = settings.visualSounds
        settings.visualSounds = true
        defer { settings.visualSounds = before }
        let session = GameSession(config: GameConfig(mode: .teamDeathmatch, map: .pixelArena, team: .defenders,
                                                     botsPerTeam: 2, network: .client), world: MapLibrary.make(.pixelArena))
        defer { session.shutdown() }
        session.mySoldier = 3
        let p = session.body.eyePosition + Vec3(4, 0, 0)
        func event(_ soldier: Int, _ x: Float) -> NetMessage {
            .event(.movement(sound: SoundID.land.rawValue, soldier: soldier, team: .terrorist,
                             x: x, y: p.y, z: p.z, volume: 1, radius: 22))
        }
        session.receive(event(3, p.x), from: "host")
        #expect(session.currentSoundCues().isEmpty)
        session.receive(event(2, p.x + 100), from: "host")
        #expect(session.currentSoundCues().isEmpty)
        session.receive(event(2, p.x), from: "host")
        #expect(session.currentSoundCues().count == 1)
        #expect(session.currentSoundCues().first?.kind == .step)
    }

    @Test func movementSoundsAlertEnemiesAndRadarKeepsAllies() throws {
        let session = GameSession(config: GameConfig(mode: .teamDeathmatch, map: .pixelArena, team: .defenders,
                                                     botsPerTeam: 2), world: MapLibrary.make(.pixelArena))
        defer { session.shutdown() }
        let enemy = try #require(session.bots.indices.first { session.hostile(.player, .bot($0)) })
        let ally = try #require(session.bots.indices.first { !session.hostile(.player, .bot($0)) })
        session.bots[enemy].body.position = session.body.position + Vec3(4, 0, 0)
        session.movementSound(.jump, at: session.body.position, volume: 1, from: .player)
        #expect(session.bots[enemy].heardPosition == session.body.position)
        session.bots[ally].body.position = session.body.position + Vec3(40, 4, 0)
        session.updateHUD(dt: 0.11)
        #expect(session.hud.radarBlips.contains { $0.teammate && $0.height == 4 })
        session.dead = true
        session.spectating = session.bots.count + 10
        session.updateHUD(dt: 0.11)
        #expect(session.hud.spectating == nil)
    }
}
