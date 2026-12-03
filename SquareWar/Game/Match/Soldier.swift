//
//  Soldier.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import simd

/// Pose and look of a soldier, used to draw bots, other players and hostages.
struct SoldierLook {
    var position: Vec3
    var yaw: Float
    var pitch: Float = 0
    var crouch: Float = 0
    var walkPhase: Float = 0
    var walkAmount: Float = 0
    var fall: Float = 0
    var hitFlash: Float = 0
    var team: Team?
    var helmet = false
    var armor = false
    var weapon: WeaponID?
    var skinTone: Float = 0.5
    var style: TeamStyle = .standard
    var muzzleFlash: Float = 0
    var climbing = false
    /// Hostages: hands tied, civilian clothes.
    var civilian = false
}

extension SoldierShape {
    /// Nearest body part hit by a ray, for any soldier pose.
    static func intersect(position: Vec3, yaw: Float, crouch: Float, origin: Vec3, direction: Vec3) -> (zone: HitZone, distance: Float)? {
        let c = cos(-yaw), s = sin(-yaw)
        let d0 = origin - position
        let o = Vec3(d0.x * c - d0.z * s, d0.y, d0.x * s + d0.z * c)
        let d = Vec3(direction.x * c - direction.z * s, direction.y, direction.x * s + direction.z * c)
        var best: (HitZone, Float)?
        for part in parts(crouch: crouch) {
            let lo = part.center - part.size / 2, hi = part.center + part.size / 2
            if let t = VoxelRaycast.intersect(origin: o, direction: d, boxMin: lo, boxMax: hi), t < (best?.1 ?? .greatestFiniteMagnitude) {
                best = (part.zone, t)
            }
        }
        return best
    }

    /// Points a viewer checks for line of sight: head and chest.
    static func sightPoints(position: Vec3, crouch: Float) -> [Vec3] {
        let k = 1 - crouch * 0.3
        return [position + Vec3(0, 1.6 * k, 0), position + Vec3(0, 1.15 * k, 0)]
    }
}

/// Draws a blocky soldier with swinging limbs and the weapon in its hands.
enum SoldierRenderer {
    static func instances(_ look: SoldierLook, light: Float, colorblind: Bool) -> [CubeInstance] {
        var out: [CubeInstance] = []
        out.reserveCapacity(44)
        let t = look.team == .terrorist
        var uniform: Vec3
        var accent: Vec3
        var trousers: Vec3
        if look.civilian {
            uniform = Vec3(0.82, 0.8, 0.72)
            accent = Vec3(0.3, 0.3, 0.34)
            trousers = Vec3(0.25, 0.3, 0.42)
        } else if t {
            uniform = colorblind ? Vec3(0.85, 0.62, 0.18) : Vec3(0.55, 0.24, 0.18)
            accent = Vec3(0.78, 0.3, 0.14)
            trousers = Vec3(0.36, 0.28, 0.2)
        } else {
            uniform = colorblind ? Vec3(0.2, 0.42, 0.88) : Vec3(0.22, 0.34, 0.55)
            accent = Vec3(0.55, 0.58, 0.62)
            trousers = Vec3(0.2, 0.24, 0.3)
        }
        if !look.civilian, let team = look.team, let custom = look.style.colors(for: team) {
            // Colour-blind team colours win over the chosen style for the uniform.
            if !colorblind { uniform = custom.uniform }
            accent = custom.accent
            trousers = custom.trousers
        }
        let skin = Vec3(0.92, 0.72, 0.56) * (0.7 + look.skinTone * 0.35)
        let flash = look.hitFlash
        let k = 1 - look.crouch * 0.3
        var base = Mat4.translation(look.position) * .rotationY(-look.yaw)
        if look.fall > 0 {
            base = base * .rotationX(-look.fall * .pi / 2 * 0.98) * .translation(Vec3(0, look.fall * 0.1, 0))
        }
        func add(_ m: Mat4, _ color: Vec3) {
            let c = color + (Vec3(1, 0.3, 0.25) - color) * flash
            out.append(CubeInstance(model: m, color: Vec4(ColorSpace.linear(c), 1), light: light))
        }
        func box(_ center: Vec3, _ size: Vec3, _ color: Vec3, _ frame: Mat4? = nil) {
            add((frame ?? base) * .translation(center) * .scale(size), color)
        }

        // Legs swing from the hips while walking.
        let swing = sin(look.walkPhase) * 0.55 * look.walkAmount * (1 - look.crouch * 0.5)
        for (side, phase) in [(Float(-0.12), swing), (Float(0.12), -swing)] {
            let hip = Vec3(side, 0.9 * k, 0)
            let leg = base * .translation(hip) * .rotationX(look.climbing ? phase * 0.6 : phase)
            box(Vec3(0, -0.45 * k, 0), Vec3(0.21, 0.9 * k, 0.24), trousers, leg)
            box(Vec3(0, -0.84 * k, -0.03), Vec3(0.23, 0.12, 0.3), Vec3(0.12, 0.1, 0.08), leg)
            if !look.civilian {
                // A camouflage patch on the thigh and a knee pad.
                box(Vec3(side * 0.2, -0.25 * k, -0.123), Vec3(0.1, 0.16 * k, 0.01), trousers * (side < 0 ? 0.72 : 1.22), leg)
                box(Vec3(0, -0.52 * k, -0.125), Vec3(0.17, 0.1, 0.02), Vec3(0.13, 0.12, 0.11), leg)
            }
        }
        // Body
        box(Vec3(0, 0.99 * k, 0), Vec3(0.46, 0.2, 0.26), uniform * 0.9)
        box(Vec3(0, 0.93 * k, 0), Vec3(0.48, 0.06, 0.28), Vec3(0.18, 0.14, 0.1))
        box(Vec3(0, 1.26 * k, 0), Vec3(0.5, 0.34, 0.28), uniform)
        if !look.civilian {
            // Blocky camouflage: darker and lighter patches front and back.
            for (offset, size, shade) in [(Vec3(-0.13, 1.33, 0), Vec3(0.12, 0.1, 0), Float(0.72)), (Vec3(0.12, 1.18, 0), Vec3(0.14, 0.08, 0), 1.25),
                                          (Vec3(0.05, 1.38, 0), Vec3(0.08, 0.06, 0), 0.8)] {
                for z: Float in [-0.145, 0.145] {
                    box(Vec3(offset.x * (z > 0 ? -1 : 1), offset.y * k, z), Vec3(size.x, size.y, 0.01), uniform * shade)
                }
            }
        }
        if look.armor {
            box(Vec3(0, 1.25 * k, -0.01), Vec3(0.54, 0.3, 0.32), uniform * 0.6)
            // Pouches on the vest.
            for x: Float in [-0.15, 0, 0.15] {
                box(Vec3(x, 1.17 * k, -0.18), Vec3(0.11, 0.1, 0.05), uniform * 0.42)
            }
        }
        if t && !look.civilian { box(Vec3(0, 1.3 * k, -0.15), Vec3(0.16, 0.12, 0.02), accent) }
        if !t && !look.civilian { box(Vec3(0, 1.32 * k, -0.15), Vec3(0.12, 0.12, 0.02), Vec3(0.85, 0.85, 0.9)) }

        // Head turns up and down a little with the aim.
        let neck = base * .translation(Vec3(0, 1.45 * k, 0)) * .rotationX(MathX.clamp(look.pitch, -0.6, 0.6) * 0.5)
        box(Vec3(0, 0.15, 0), Vec3(0.34, 0.34, 0.34), skin, neck)
        box(Vec3(-0.07, 0.17, -0.172), Vec3(0.06, 0.05, 0.01), Vec3(0.1, 0.1, 0.12), neck)
        box(Vec3(0.07, 0.17, -0.172), Vec3(0.06, 0.05, 0.01), Vec3(0.1, 0.1, 0.12), neck)
        if look.civilian {
            box(Vec3(0, 0.3, 0.01), Vec3(0.36, 0.08, 0.36), Vec3(0.35, 0.24, 0.14), neck)
        } else if look.helmet {
            box(Vec3(0, 0.28, 0.01), Vec3(0.38, 0.12, 0.38), t ? Vec3(0.36, 0.3, 0.22) : Vec3(0.2, 0.26, 0.34), neck)
            // Goggles on the helmet's front edge.
            box(Vec3(0, 0.25, -0.19), Vec3(0.3, 0.06, 0.02), Vec3(0.08, 0.08, 0.09), neck)
            for x: Float in [-0.07, 0.07] {
                box(Vec3(x, 0.25, -0.2), Vec3(0.08, 0.04, 0.01), t ? Vec3(0.85, 0.55, 0.2) : Vec3(0.45, 0.85, 1), neck)
            }
        } else if t {
            box(Vec3(0, 0.2, 0.01), Vec3(0.36, 0.2, 0.36), accent * 0.8, neck)
            box(Vec3(0, 0.05, -0.02), Vec3(0.35, 0.12, 0.33), accent * 0.8, neck)
        } else {
            box(Vec3(0, 0.3, 0), Vec3(0.36, 0.06, 0.36), Vec3(0.12, 0.12, 0.14), neck)
        }

        // Arms hold the weapon forward, following the aim.
        let shoulderY = 1.36 * k
        let aim = MathX.clamp(look.pitch, -1, 1)
        if look.civilian {
            for side in [Float(-0.34), 0.34] {
                box(Vec3(side * 0.8, 1.12 * k, 0.12), Vec3(0.16, 0.5, 0.18), uniform * 0.95)
            }
        } else if let weapon = look.weapon {
            let gun = base * .translation(Vec3(0.08, shoulderY - 0.12, -0.2)) * .rotationX(aim)
            let right = gun * .translation(Vec3(0.18, 0, 0.12)) * .rotationX(-.pi / 2 + 0.25)
            box(Vec3(0, -0.18, 0), Vec3(0.15, 0.4, 0.17), uniform * 0.95, right)
            box(Vec3(0, -0.4, 0), Vec3(0.14, 0.1, 0.15), skin, right)
            let left = gun * .translation(Vec3(-0.22, 0, 0.05)) * .rotationY(0.6) * .rotationX(-.pi / 2 + 0.15)
            box(Vec3(0, -0.2, 0), Vec3(0.15, 0.44, 0.17), uniform * 0.95, left)
            box(Vec3(0, -0.44, 0), Vec3(0.14, 0.1, 0.15), skin, left)
            let model = gun * .translation(Vec3(0.02, 0.02, -0.18)) * .scale(Vec3(repeating: 1.35))
            for b in WeaponModel.boxes(for: weapon) where b.part != .arm && b.part != .hand && b.part != .glove {
                out.append(CubeInstance(model: model * b.transform, color: Vec4(ColorSpace.linear(b.color), 1), light: light))
            }
            if look.muzzleFlash > 0.05 {
                let tip = WeaponModel.muzzle(for: weapon)
                let m = model * .translation(tip) * .scale(Vec3(repeating: 0.12 * look.muzzleFlash))
                out.append(CubeInstance(model: m, color: Vec4(1, 0.8, 0.4, 0.9), emissive: true))
            }
        } else {
            for side in [Float(-0.34), 0.34] {
                box(Vec3(side, 1.16 * k, 0), Vec3(0.16, 0.54, 0.18), uniform * 0.95)
            }
        }
        return out
    }
}
