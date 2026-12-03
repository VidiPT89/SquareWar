//
//  MapEditor.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import simd

/// What the editor hand holds: a block to place, or a marker for spawns and sites.
enum EditorTool: Equatable {
    case block(Block)
    case spawn(Team)
    case site(Int)

    static let all: [EditorTool] = [
        .block(.grass), .block(.dirt), .block(.sand), .block(.stone), .block(.cobble), .block(.brick),
        .block(.sandstoneBrick), .block(.concrete), .block(.concreteDark), .block(.planks), .block(.darkPlanks), .block(.log),
        .block(.leaves), .block(.glass), .block(.crate), .block(.metal), .block(.containerRed), .block(.containerBlue),
        .block(.snow), .block(.ice), .block(.water), .block(.clayWhite), .block(.mossStone), .block(.hay),
        .block(.lamp), .block(.ladder), .block(.slabStone), .block(.hazard),
        .spawn(.terrorist), .spawn(.counterTerrorist), .site(0), .site(1)
    ]

    var titleKey: String {
        switch self {
        case .block(let b): "block.\(b)"
        case .spawn(let t): t == .terrorist ? "editor.tool.spawnT" : "editor.tool.spawnCT"
        case .site(let i): i == 0 ? "editor.tool.siteA" : "editor.tool.siteB"
        }
    }

    var color: Vec3 {
        switch self {
        case .block(let b): b.info.particleColor
        case .spawn(let t): t == .terrorist ? Vec3(0.85, 0.35, 0.22) : Vec3(0.25, 0.5, 0.9)
        case .site(let i): i == 0 ? Vec3(0.9, 0.2, 0.15) : Vec3(0.2, 0.45, 0.9)
        }
    }
}

/// The editor's working state inside a session.
struct EditorState {
    var map: CustomMap?
    var toolIndex = 0
    var cooldown: Float = 0
    var dirty = false
    var lightingDirty = false
    var lightingTimer: Float = 0
    var saveTimer: Float = 0
    var edits = 0
    /// Each undo step: the cells it changed and what they held before.
    var undo: [[(BlockPos, Block)]] = []
    /// First corner of a box being filled or cleared, set with the use key.
    var corner: BlockPos?
    static let undoLimit = 100
    static let boxLimit = 6000
}

/// For the HUD.
struct EditorStatus: Equatable {
    var toolKey: String
    var color: Vec3
    var index: Int
    var count: Int
    var spawnsT: Int
    var spawnsCT: Int
    var sites: Int
    var saved: Bool
    var boxCorner = false
    var canUndo = false
}

/// Building a map in the first person: fly with movement, jump to rise and crouch to sink;
/// fire removes the block in the crosshair, aim places the chosen one against it,
/// and the weapon keys or the wheel change what is placed.
extension GameSession {
    var isEditing: Bool { config.editing }
    var editorTool: EditorTool { EditorTool.all[editor.toolIndex % EditorTool.all.count] }

    func startEditor() {
        guard isEditing, let id = config.customMap else { return }
        editor.map = CustomMapStore.shared.map(id)
        body.position = Vec3(Float(CustomMap.sizeX) / 2, Float(CustomMap.ground + 4), 6)
        yaw = 0
        pitch = -0.35
        previousEye = body.eyePosition
        hud.set(\.missionStatus, nil)
    }

    func updateEditor(_ dt: Float) {
        fly(dt)
        editor.cooldown = max(0, editor.cooldown - dt)
        if pendingPressed.contains(.nextWeapon) || pendingPressed.contains(.slot1) { editor.toolIndex = (editor.toolIndex + 1) % EditorTool.all.count }
        if pendingPressed.contains(.previousWeapon) || pendingPressed.contains(.slot2) {
            editor.toolIndex = (editor.toolIndex - 1 + EditorTool.all.count) % EditorTool.all.count
        }
        if pendingPressed.contains(.slot3) { editor.toolIndex = EditorTool.all.firstIndex(of: .spawn(.terrorist)) ?? 0 }
        if pendingPressed.contains(.slot4) { editor.toolIndex = EditorTool.all.firstIndex(of: .site(0)) ?? 0 }
        if pendingPressed.contains(.reload) { editorUndo() }
        if pendingPressed.contains(.use) { toggleCorner() }
        let remove = pendingPressed.contains(.fire) || (heldActions.contains(.fire) && editor.cooldown == 0)
        let place = pendingPressed.contains(.aim) || (heldActions.contains(.aim) && editor.cooldown == 0)
        if remove { editorRemove() } else if place { editorPlace() }

        if editor.lightingDirty {
            editor.lightingTimer -= dt
            if editor.lightingTimer <= 0 {
                world.computeLighting()
                world.markAllChunksDirty()
                editor.lightingDirty = false
            }
        }
        editor.saveTimer += dt
        if editor.dirty && editor.saveTimer > 20 { saveEditedMap() }
        audio.updateListener(position: body.eyePosition, forward: MathX.forward(yaw: yaw, pitch: pitch))
        updateEditorHUD()
    }

    /// Free flight through blocks, kept inside the map.
    private func fly(_ dt: Float) {
        let speed: Float = heldActions.contains(.walk) ? 4 : 10
        let forward = Vec3(sin(yaw), 0, -cos(yaw))
        let right = Vec3(cos(yaw), 0, sin(yaw))
        var v = forward * moveInput.y + right * moveInput.x
        if heldActions.contains(.jump) { v.y += 1 }
        if heldActions.contains(.crouch) { v.y -= 1 }
        if simd_length(v) > 1 { v = simd_normalize(v) }
        body.velocity = .zero
        body.onGround = false
        var p = body.position + v * speed * dt
        p.x = min(Float(world.sizeX) - 0.5, max(0.5, p.x))
        p.z = min(Float(world.sizeZ) - 0.5, max(0.5, p.z))
        p.y = min(Float(world.sizeY) + 6, max(0.5, p.y))
        body.position = p
    }

    /// The block in the crosshair, within reach.
    func editorTarget() -> RayHit? {
        VoxelRaycast.first(origin: body.eyePosition, direction: MathX.forward(yaw: yaw, pitch: pitch), maxDistance: 9) { x, y, z in
            self.world.block(x, y, z) != .air
        }
    }

    private func editorRemove() {
        guard let hit = editorTarget() else { return }
        editor.cooldown = 0.2
        switch editorTool {
        case .spawn(let team):
            removeSpawn(near: hit.block, team: team)
        case .site(let i):
            if i == 0 { editor.map?.siteA = nil } else { editor.map?.siteB = nil }
            editor.dirty = true
        case .block:
            guard hit.block.y > 0 else { audio.play(.deny); return }
            let info = world.block(hit.block.x, hit.block.y, hit.block.z).info
            if let corner = editor.corner {
                applyBox(from: corner, to: hit.block, block: .air)
                return
            }
            record([(hit.block, world.block(hit.block.x, hit.block.y, hit.block.z))])
            world.set(hit.block.x, hit.block.y, hit.block.z, .air)
            effects.blockBreak(hit.block, color: info.particleColor, glass: info.material == .glass)
            audio.play(.crateBreak, at: hit.block.center, volume: 0.5)
            changed()
        }
    }

    private func editorPlace() {
        guard let hit = editorTarget() else { return }
        editor.cooldown = 0.2
        let n = hit.normal
        let cell = BlockPos(hit.block.x + n.x, hit.block.y + n.y, hit.block.z + n.z)
        guard world.inBounds(cell.x, cell.y, cell.z) else { audio.play(.deny); return }
        switch editorTool {
        case .block(let block):
            // Never inside the editor's own body.
            let feet = BlockPos(Int(floor(body.position.x)), Int(floor(body.position.y)), Int(floor(body.position.z)))
            if let corner = editor.corner {
                applyBox(from: corner, to: cell, block: block)
                return
            }
            guard cell != feet && cell != BlockPos(feet.x, feet.y + 1, feet.z) else { audio.play(.deny); return }
            record([(cell, world.block(cell.x, cell.y, cell.z))])
            world.set(cell.x, cell.y, cell.z, block)
            audio.play(.uiClick, at: cell.center, volume: 0.6)
            changed()
        case .spawn(let team):
            let spot = [cell.x, cell.y, cell.z]
            if team == .terrorist { editor.map?.spawnsT.append(spot) } else { editor.map?.spawnsCT.append(spot) }
            editor.dirty = true
            audio.play(.uiClick)
        case .site(let i):
            if i == 0 { editor.map?.siteA = [cell.x, cell.y, cell.z] } else { editor.map?.siteB = [cell.x, cell.y, cell.z] }
            editor.dirty = true
            audio.play(.uiClick)
        }
    }

    private func removeSpawn(near block: BlockPos, team: Team) {
        guard var map = editor.map else { return }
        func close(_ s: [Int]) -> Bool { s.count == 3 && abs(s[0] - block.x) <= 1 && abs(s[2] - block.z) <= 1 && abs(s[1] - block.y) <= 2 }
        if team == .terrorist { map.spawnsT.removeAll(where: close) } else { map.spawnsCT.removeAll(where: close) }
        editor.map = map
        editor.dirty = true
    }

    /// Remembers what a change replaces, for undo.
    private func record(_ cells: [(BlockPos, Block)]) {
        editor.undo.append(cells)
        if editor.undo.count > EditorState.undoLimit { editor.undo.removeFirst() }
    }

    func editorUndo() {
        guard let last = editor.undo.popLast() else { audio.play(.deny); return }
        for (pos, block) in last.reversed() { world.set(pos.x, pos.y, pos.z, block) }
        audio.play(.uiBack)
        changed()
    }

    /// The use key marks the first corner of a box; the next place or remove fills or clears up to the second.
    private func toggleCorner() {
        if editor.corner != nil { editor.corner = nil; audio.play(.uiBack); return }
        guard let hit = editorTarget() else { return }
        editor.corner = hit.block
        audio.play(.uiClick)
    }

    func applyBox(from a: BlockPos, to b: BlockPos, block: Block) {
        let lo = BlockPos(min(a.x, b.x), max(1, min(a.y, b.y)), min(a.z, b.z))
        let hi = BlockPos(max(a.x, b.x), max(a.y, b.y), max(a.z, b.z))
        let volume = (hi.x - lo.x + 1) * (hi.y - lo.y + 1) * (hi.z - lo.z + 1)
        guard volume > 0, volume <= EditorState.boxLimit else { audio.play(.deny); return }
        var before: [(BlockPos, Block)] = []
        for y in lo.y...hi.y {
            for z in lo.z...hi.z {
                for x in lo.x...hi.x where world.inBounds(x, y, z) && world.block(x, y, z) != block {
                    before.append((BlockPos(x, y, z), world.block(x, y, z)))
                    world.set(x, y, z, block)
                }
            }
        }
        editor.corner = nil
        guard !before.isEmpty else { return }
        record(before)
        audio.play(.crateBreak, volume: 0.5)
        changed()
    }

    private func changed() {
        editor.dirty = true
        editor.edits += 1
        editor.lightingDirty = true
        editor.lightingTimer = 0.4
    }

    func saveEditedMap() {
        guard isEditing, var map = editor.map else { return }
        map.capture(world)
        editor.map = map
        CustomMapStore.shared.save(map)
        editor.dirty = false
        editor.saveTimer = 0
    }

    func updateEditorHUD() {
        let tool = editorTool
        hud.set(\.editor, EditorStatus(toolKey: tool.titleKey, color: tool.color, index: editor.toolIndex + 1, count: EditorTool.all.count,
                                       spawnsT: editor.map?.spawnsT.count ?? 0, spawnsCT: editor.map?.spawnsCT.count ?? 0,
                                       sites: (editor.map?.siteA == nil ? 0 : 1) + (editor.map?.siteB == nil ? 0 : 1), saved: !editor.dirty,
                                       boxCorner: editor.corner != nil, canUndo: !editor.undo.isEmpty))
    }

    /// Spawn and site markers, and an outline on the block in the crosshair.
    func appendEditorMarkers(to frame: inout FrameData, time: Float) {
        guard let map = editor.map else { return }
        for (list, team) in [(map.spawnsT, Team.terrorist), (map.spawnsCT, .counterTerrorist)] {
            let c = EditorTool.spawn(team).color
            for s in list where s.count == 3 {
                let base = Vec3(Float(s[0]) + 0.5, Float(s[1]), Float(s[2]) + 0.5)
                frame.translucent.append(.box(center: base + Vec3(0, 0.9, 0), size: Vec3(0.5, 1.8, 0.5), color: Vec4(c, 0.45), emissive: true))
            }
        }
        for (i, site) in [map.siteA, map.siteB].enumerated() {
            guard let s = site, s.count == 3 else { continue }
            let c = EditorTool.site(i).color
            let base = Vec3(Float(s[0]) + 0.5, Float(s[1]), Float(s[2]) + 0.5)
            frame.translucent.append(.box(center: base + Vec3(0, 0.05, 0), size: Vec3(9, 0.1, 9), color: Vec4(c, 0.3), emissive: true))
            frame.translucent.append(.box(center: base + Vec3(0, 1.5 + sin(time * 2) * 0.1, 0), size: Vec3(0.6, 0.6, 0.6), color: Vec4(c, 0.9), emissive: true))
        }
        if let hit = editorTarget() {
            if let c = editor.corner {
                let lo = Vec3(Float(min(c.x, hit.block.x)), Float(min(c.y, hit.block.y)), Float(min(c.z, hit.block.z)))
                let hi = Vec3(Float(max(c.x, hit.block.x) + 1), Float(max(c.y, hit.block.y) + 1), Float(max(c.z, hit.block.z) + 1))
                frame.translucent.append(.box(center: (lo + hi) / 2, size: hi - lo + 0.04, color: Vec4(1, 0.48, 0, 0.22), emissive: true))
            } else {
                frame.translucent.append(.box(center: hit.block.center, size: Vec3(1.04, 1.04, 1.04), color: Vec4(1, 1, 1, 0.18), emissive: true))
            }
        }
    }
}

extension World {
    /// Every chunk is drawn again, after the light changed.
    func markAllChunksDirty() {
        for y in 0..<chunksY { for z in 0..<chunksZ { for x in 0..<chunksX { dirtyChunks.insert(BlockPos(x, y, z)) } } }
    }
}
