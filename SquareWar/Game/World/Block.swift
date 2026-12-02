//
//  Block.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation

/// Every kind of block a map can contain.
nonisolated enum Block: UInt8, CaseIterable, Sendable {
    case air = 0
    case sand
    case sandstone
    case sandstoneBrick
    case sandstoneSmooth
    case sandstoneChiseled
    case stone
    case cobble
    case planks
    case crate
    case glass
    case metal
    case grass
    case dirt
    case leaves
    case log
    case lamp
    case clayRed
    case clayBlue
    case clayWhite
    case tiles
    case brick
    case bedrock
    case awningRed
    case awningCream
    case slabSandstone
    case slabPlanks
    case slabStone
    case target
    case concrete
    case concreteDark
    case gravel
    case paintRed
    case paintBlue
    case sandRipple
    case hay
    case barrel
    case ladder
    case snow
    case ice
    case water
    case containerRed
    case containerBlue
    case containerGreen
    case containerYellow
    case metalGrate
    case carpet
    case officeWall
    case ceilingTile
    case mossStone
    case darkPlanks
    case jungleLeaves
    case mud
    case steelBeam
    case hazard
    case arenaBlue
    case arenaOrange
    case arenaWhite

    var info: BlockInfo { BlockInfo.table[Int(rawValue)] }
}

nonisolated enum BlockShape: Sendable { case full, slab }

/// Sound and particle family of a block surface.
nonisolated enum SurfaceMaterial: Sendable { case stone, sand, wood, metal, glass, foliage, cloth }

/// Static properties of a block type.
nonisolated struct BlockInfo: Sendable {
    var solid = true
    /// Hides the faces of the blocks touching it.
    var opaque = true
    /// Drawn in the blended pass (glass).
    var translucent = false
    /// Uses alpha test (leaves).
    var cutout = false
    /// Lets light through, even if it is drawn.
    var lightTransparent = false
    var shape: BlockShape = .full
    var top: Texture = .sand
    var side: Texture = .sand
    var bottom: Texture = .sand
    /// Damage kept by a bullet that goes through it (0 stops bullets).
    var penetration: Float = 0
    /// Hit points of breakable blocks (0 is unbreakable).
    var hitPoints: Int = 0
    var emission: UInt8 = 0
    /// Ladders: soldiers inside climb up and down.
    var climbable = false
    /// Water: slows movement, no collision.
    var liquid = false
    /// Ice: very little friction.
    var slippery = false
    var material: SurfaceMaterial = .stone
    var particleColor: Vec3 = Vec3(0.8, 0.7, 0.5)

    static let table: [BlockInfo] = Block.allCases.map(make)

    // swiftlint:disable:next cyclomatic_complexity function_body_length
    private static func make(_ block: Block) -> BlockInfo {
        var i = BlockInfo()
        switch block {
        case .air:
            i.solid = false; i.opaque = false; i.lightTransparent = true
        case .sand:
            i.top = .sand; i.side = .sand; i.bottom = .sand; i.material = .sand; i.particleColor = Vec3(0.88, 0.78, 0.55)
        case .sandRipple:
            i.top = .sandRipple; i.side = .sand; i.bottom = .sand; i.material = .sand; i.particleColor = Vec3(0.88, 0.78, 0.55)
        case .sandstone:
            i.top = .sandstoneTop; i.side = .sandstone; i.bottom = .sandstoneTop; i.particleColor = Vec3(0.85, 0.72, 0.5)
        case .sandstoneBrick:
            i.top = .sandstoneTop; i.side = .sandstoneBrick; i.bottom = .sandstoneTop; i.particleColor = Vec3(0.85, 0.72, 0.5)
        case .sandstoneSmooth:
            i.top = .sandstoneSmooth; i.side = .sandstoneSmooth; i.bottom = .sandstoneSmooth; i.particleColor = Vec3(0.9, 0.8, 0.6)
        case .sandstoneChiseled:
            i.top = .sandstoneTop; i.side = .sandstoneChiseled; i.bottom = .sandstoneTop; i.particleColor = Vec3(0.85, 0.72, 0.5)
        case .stone:
            i.top = .stone; i.side = .stone; i.bottom = .stone; i.particleColor = Vec3(0.55, 0.55, 0.56)
        case .cobble:
            i.top = .cobble; i.side = .cobble; i.bottom = .cobble; i.particleColor = Vec3(0.5, 0.5, 0.5)
        case .planks:
            i.top = .planks; i.side = .planks; i.bottom = .planks; i.material = .wood; i.penetration = 0.75; i.particleColor = Vec3(0.62, 0.45, 0.26)
        case .crate:
            i.top = .crateTop; i.side = .crate; i.bottom = .crateTop; i.material = .wood; i.penetration = 0.7; i.hitPoints = 90
            i.lightTransparent = true; i.particleColor = Vec3(0.66, 0.48, 0.26)
        case .glass:
            i.opaque = false; i.translucent = true; i.lightTransparent = true; i.top = .glass; i.side = .glass; i.bottom = .glass
            i.material = .glass; i.penetration = 0.9; i.hitPoints = 1; i.particleColor = Vec3(0.75, 0.9, 0.95)
        case .metal:
            i.top = .metal; i.side = .metal; i.bottom = .metal; i.material = .metal; i.particleColor = Vec3(0.6, 0.62, 0.66)
        case .grass:
            i.top = .grassTop; i.side = .grassSide; i.bottom = .dirt; i.material = .foliage; i.particleColor = Vec3(0.4, 0.6, 0.25)
        case .dirt:
            i.top = .dirt; i.side = .dirt; i.bottom = .dirt; i.material = .sand; i.particleColor = Vec3(0.5, 0.36, 0.24)
        case .leaves:
            i.opaque = false; i.cutout = true; i.lightTransparent = true; i.top = .leaves; i.side = .leaves; i.bottom = .leaves
            i.material = .foliage; i.penetration = 0.95; i.particleColor = Vec3(0.3, 0.55, 0.2)
        case .log:
            i.top = .logTop; i.side = .logSide; i.bottom = .logTop; i.material = .wood; i.penetration = 0.5; i.particleColor = Vec3(0.45, 0.32, 0.2)
        case .lamp:
            i.top = .lamp; i.side = .lamp; i.bottom = .lamp; i.emission = 14; i.material = .glass; i.particleColor = Vec3(1, 0.85, 0.5)
        case .clayRed:
            i.top = .clayRed; i.side = .clayRed; i.bottom = .clayRed; i.particleColor = Vec3(0.7, 0.32, 0.22)
        case .clayBlue:
            i.top = .clayBlue; i.side = .clayBlue; i.bottom = .clayBlue; i.particleColor = Vec3(0.25, 0.4, 0.6)
        case .clayWhite:
            i.top = .clayWhite; i.side = .clayWhite; i.bottom = .clayWhite; i.particleColor = Vec3(0.9, 0.88, 0.84)
        case .tiles:
            i.top = .tiles; i.side = .tiles; i.bottom = .tiles; i.particleColor = Vec3(0.75, 0.6, 0.45)
        case .brick:
            i.top = .brick; i.side = .brick; i.bottom = .brick; i.particleColor = Vec3(0.62, 0.3, 0.22)
        case .bedrock:
            i.top = .bedrock; i.side = .bedrock; i.bottom = .bedrock; i.particleColor = Vec3(0.3, 0.3, 0.3)
        case .awningRed:
            i.top = .awningRed; i.side = .awningRed; i.bottom = .awningRed; i.material = .cloth; i.penetration = 0.95; i.particleColor = Vec3(0.75, 0.2, 0.18)
        case .awningCream:
            i.top = .awningCream; i.side = .awningCream; i.bottom = .awningCream; i.material = .cloth; i.penetration = 0.95; i.particleColor = Vec3(0.9, 0.85, 0.7)
        case .slabSandstone:
            i.shape = .slab; i.opaque = false; i.top = .sandstoneSmooth; i.side = .sandstoneSmooth; i.bottom = .sandstoneSmooth; i.particleColor = Vec3(0.9, 0.8, 0.6)
        case .slabPlanks:
            i.shape = .slab; i.opaque = false; i.top = .planks; i.side = .planks; i.bottom = .planks; i.material = .wood; i.penetration = 0.75; i.particleColor = Vec3(0.62, 0.45, 0.26)
        case .slabStone:
            i.shape = .slab; i.opaque = false; i.top = .stone; i.side = .stone; i.bottom = .stone; i.particleColor = Vec3(0.55, 0.55, 0.56)
        case .target:
            i.top = .target; i.side = .target; i.bottom = .target; i.particleColor = Vec3(0.9, 0.3, 0.25)
        case .concrete:
            i.top = .concrete; i.side = .concrete; i.bottom = .concrete; i.particleColor = Vec3(0.78, 0.78, 0.76)
        case .concreteDark:
            i.top = .concreteDark; i.side = .concreteDark; i.bottom = .concreteDark; i.particleColor = Vec3(0.35, 0.36, 0.38)
        case .gravel:
            i.top = .gravel; i.side = .gravel; i.bottom = .gravel; i.material = .sand; i.particleColor = Vec3(0.55, 0.52, 0.48)
        case .paintRed:
            i.top = .paintRed; i.side = .paintRed; i.bottom = .paintRed; i.particleColor = Vec3(0.8, 0.15, 0.12)
        case .paintBlue:
            i.top = .paintBlue; i.side = .paintBlue; i.bottom = .paintBlue; i.particleColor = Vec3(0.15, 0.35, 0.8)
        case .hay:
            i.top = .hayTop; i.side = .haySide; i.bottom = .hayTop; i.material = .foliage; i.penetration = 0.8; i.particleColor = Vec3(0.85, 0.72, 0.3)
        case .barrel:
            i.top = .barrelTop; i.side = .barrelSide; i.bottom = .barrelTop; i.material = .metal; i.particleColor = Vec3(0.3, 0.45, 0.35)
        case .ladder:
            i.solid = false; i.opaque = false; i.cutout = true; i.lightTransparent = true; i.climbable = true
            i.top = .ladder; i.side = .ladder; i.bottom = .ladder; i.material = .wood; i.penetration = 0.95; i.particleColor = Vec3(0.55, 0.4, 0.22)
        case .snow:
            i.top = .snow; i.side = .snow; i.bottom = .snow; i.material = .sand; i.particleColor = Vec3(0.95, 0.97, 1)
        case .ice:
            i.top = .ice; i.side = .ice; i.bottom = .ice; i.material = .glass; i.slippery = true; i.particleColor = Vec3(0.75, 0.88, 0.98)
        case .water:
            i.solid = false; i.opaque = false; i.translucent = true; i.lightTransparent = true; i.liquid = true
            i.top = .water; i.side = .water; i.bottom = .water; i.material = .cloth; i.penetration = 1; i.particleColor = Vec3(0.3, 0.5, 0.7)
        case .containerRed:
            i.top = .containerTop; i.side = .containerRed; i.bottom = .containerTop; i.material = .metal; i.penetration = 0.55; i.particleColor = Vec3(0.7, 0.2, 0.15)
        case .containerBlue:
            i.top = .containerTop; i.side = .containerBlue; i.bottom = .containerTop; i.material = .metal; i.penetration = 0.55; i.particleColor = Vec3(0.2, 0.35, 0.7)
        case .containerGreen:
            i.top = .containerTop; i.side = .containerGreen; i.bottom = .containerTop; i.material = .metal; i.penetration = 0.55; i.particleColor = Vec3(0.2, 0.55, 0.3)
        case .containerYellow:
            i.top = .containerTop; i.side = .containerYellow; i.bottom = .containerTop; i.material = .metal; i.penetration = 0.55; i.particleColor = Vec3(0.85, 0.65, 0.15)
        case .metalGrate:
            i.opaque = false; i.cutout = true; i.lightTransparent = true; i.top = .metalGrate; i.side = .metalGrate; i.bottom = .metalGrate
            i.material = .metal; i.penetration = 0.8; i.particleColor = Vec3(0.5, 0.52, 0.55)
        case .carpet:
            i.top = .carpet; i.side = .carpet; i.bottom = .carpet; i.material = .cloth; i.particleColor = Vec3(0.3, 0.32, 0.4)
        case .officeWall:
            i.top = .ceilingTile; i.side = .officeWall; i.bottom = .ceilingTile; i.material = .wood; i.penetration = 0.6; i.particleColor = Vec3(0.85, 0.82, 0.74)
        case .ceilingTile:
            i.top = .ceilingTile; i.side = .ceilingTile; i.bottom = .ceilingTile; i.particleColor = Vec3(0.9, 0.9, 0.88)
        case .mossStone:
            i.top = .mossStone; i.side = .mossStone; i.bottom = .stone; i.particleColor = Vec3(0.42, 0.5, 0.36)
        case .darkPlanks:
            i.top = .darkPlanks; i.side = .darkPlanks; i.bottom = .darkPlanks; i.material = .wood; i.penetration = 0.75; i.particleColor = Vec3(0.35, 0.24, 0.15)
        case .jungleLeaves:
            i.opaque = false; i.cutout = true; i.lightTransparent = true; i.top = .jungleLeaves; i.side = .jungleLeaves; i.bottom = .jungleLeaves
            i.material = .foliage; i.penetration = 0.95; i.particleColor = Vec3(0.18, 0.45, 0.16)
        case .mud:
            i.top = .mud; i.side = .mud; i.bottom = .mud; i.material = .sand; i.particleColor = Vec3(0.38, 0.28, 0.18)
        case .steelBeam:
            i.top = .steelBeam; i.side = .steelBeam; i.bottom = .steelBeam; i.material = .metal; i.particleColor = Vec3(0.45, 0.47, 0.5)
        case .hazard:
            i.top = .hazard; i.side = .hazard; i.bottom = .hazard; i.material = .metal; i.particleColor = Vec3(0.9, 0.75, 0.1)
        case .arenaBlue:
            i.top = .arenaBlue; i.side = .arenaBlue; i.bottom = .arenaBlue; i.particleColor = Vec3(0.2, 0.4, 0.85)
        case .arenaOrange:
            i.top = .arenaOrange; i.side = .arenaOrange; i.bottom = .arenaOrange; i.particleColor = Vec3(0.95, 0.5, 0.1)
        case .arenaWhite:
            i.top = .arenaWhite; i.side = .arenaWhite; i.bottom = .arenaWhite; i.particleColor = Vec3(0.9, 0.9, 0.92)
        }
        return i
    }
}
