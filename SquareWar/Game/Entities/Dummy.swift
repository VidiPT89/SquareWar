//
//  Dummy.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import simd

nonisolated enum HitZone: Sendable {
    case head, chest, stomach, arms, legs

    var multiplier: Float {
        switch self {
        case .head: 4
        case .chest: 1
        case .stomach: 1.25
        case .arms: 1
        case .legs: 0.75
        }
    }

    var armoured: Bool { self != .legs }
}

/// A box of a soldier's body, in its local space (feet at the origin, facing -Z).
nonisolated struct BodyPart: Sendable {
    var zone: HitZone
    var center: Vec3
    var size: Vec3
}

/// The blocky soldier shape shared by training dummies (and later by bots).
nonisolated enum SoldierShape {
    static let parts: [BodyPart] = [
        BodyPart(zone: .head, center: Vec3(0, 1.6, 0), size: Vec3(0.34, 0.34, 0.34)),
        BodyPart(zone: .chest, center: Vec3(0, 1.26, 0), size: Vec3(0.5, 0.34, 0.28)),
        BodyPart(zone: .stomach, center: Vec3(0, 0.99, 0), size: Vec3(0.46, 0.2, 0.26)),
        BodyPart(zone: .arms, center: Vec3(-0.34, 1.16, 0), size: Vec3(0.16, 0.54, 0.18)),
        BodyPart(zone: .arms, center: Vec3(0.34, 1.16, 0), size: Vec3(0.16, 0.54, 0.18)),
        BodyPart(zone: .legs, center: Vec3(-0.12, 0.45, 0), size: Vec3(0.21, 0.9, 0.24)),
        BodyPart(zone: .legs, center: Vec3(0.12, 0.45, 0), size: Vec3(0.21, 0.9, 0.24))
    ]

    /// Body parts squashed for a crouch amount (0 standing, 1 crouched).
    static func parts(crouch: Float) -> [BodyPart] {
        guard crouch > 0.001 else { return parts }
        let k = 1 - crouch * 0.3
        return parts.map { p in
            var q = p
            q.center.y *= k
            if p.zone == .legs { q.size.y *= k }
            return q
        }
    }
}

/// Training target that stands, strafes or crouches and comes back after being taken down.
struct Dummy {
    let spot: DummySpot
    let index: Int
    var position: Vec3
    var yaw: Float
    var health: Float = 100
    var armor: Float = 0
    var helmet = false
    var alive = true
    var deathTimer: Float = 0
    var fall: Float = 0
    var hitFlash: Float = 0
    var crouch: Float = 0
    var phase: Float

    init(spot: DummySpot, index: Int) {
        self.spot = spot
        self.index = index
        position = spot.position
        yaw = spot.yaw
        phase = Float(index) * 1.7
        respawn()
    }

    var isTerrorist: Bool { index % 2 == 0 }

    mutating func respawn() {
        health = 100
        armor = spot.armored ? 100 : 0
        helmet = spot.armored
        alive = true
        deathTimer = 0
        fall = 0
        position = spot.position
    }

    mutating func update(dt: Float, facing target: Vec3) {
        hitFlash = max(0, hitFlash - dt * 4)
        if !alive {
            deathTimer += dt
            fall = min(1, fall + dt * 3.2)
            if deathTimer > 2.6 { respawn() }
            return
        }
        phase += dt
        switch spot.motion {
        case .still:
            crouch = MathX.damp(crouch, 0, rate: 10, dt: dt)
        case .strafe(let width):
            position.x = spot.position.x + sin(phase * 1.3) * width
            crouch = 0
        case .crouch:
            let wants: Float = sin(phase * 1.6) > 0.2 ? 1 : 0
            crouch = MathX.damp(crouch, wants, rate: 12, dt: dt)
        }
        let d = target - position
        let desired = atan2(d.x, -d.z)
        var delta = desired - yaw
        while delta > .pi { delta -= 2 * .pi }
        while delta < -.pi { delta += 2 * .pi }
        yaw += delta * min(1, dt * 3)
    }

    /// World to local transform used for hit tests.
    func toLocal(_ p: Vec3) -> Vec3 {
        let d = p - position
        let c = cos(-yaw), s = sin(-yaw)
        return Vec3(d.x * c - d.z * s, d.y, d.x * s + d.z * c)
    }

    func toLocalDirection(_ v: Vec3) -> Vec3 {
        let c = cos(-yaw), s = sin(-yaw)
        return Vec3(v.x * c - v.z * s, v.y, v.x * s + v.z * c)
    }

    /// Nearest body part hit by a ray, with its distance.
    func intersect(origin: Vec3, direction: Vec3) -> (zone: HitZone, distance: Float)? {
        guard alive else { return nil }
        let o = toLocal(origin), d = toLocalDirection(direction)
        var best: (HitZone, Float)?
        for part in SoldierShape.parts(crouch: crouch) {
            let lo = part.center - part.size / 2, hi = part.center + part.size / 2
            if let t = VoxelRaycast.intersect(origin: o, direction: d, boxMin: lo, boxMax: hi), t < (best?.1 ?? .greatestFiniteMagnitude) {
                best = (part.zone, t)
            }
        }
        return best
    }

    /// Boxes to draw: the body plus clothes, helmet and boots.
    func instances(light: Float, colorblind: Bool) -> [CubeInstance] {
        var out: [CubeInstance] = []
        let tColor = colorblind ? Vec3(0.85, 0.65, 0.2) : Vec3(0.62, 0.44, 0.26)
        let ctColor = colorblind ? Vec3(0.2, 0.4, 0.85) : Vec3(0.24, 0.32, 0.46)
        let uniform = isTerrorist ? tColor : ctColor
        let accent = isTerrorist ? Vec3(0.8, 0.32, 0.12) : Vec3(0.12, 0.16, 0.24)
        let skin = Vec3(0.86, 0.66, 0.5)
        let flash = hitFlash
        var base = Mat4.translation(position) * .rotationY(-yaw)
        if !alive {
            // Topple backwards around the feet.
            base = base * .rotationX(-fall * .pi / 2 * 0.98) * .translation(Vec3(0, fall * 0.1, 0))
        }
        func add(_ center: Vec3, _ size: Vec3, _ color: Vec3) {
            let c = color + (Vec3(1, 0.3, 0.25) - color) * flash
            out.append(CubeInstance(model: base * .translation(center) * .scale(size), color: Vec4(ColorSpace.linear(c), 1), light: light))
        }
        for part in SoldierShape.parts(crouch: crouch) {
            switch part.zone {
            case .head:
                add(part.center, part.size, skin)
                add(part.center + Vec3(0, 0.02, -0.172), Vec3(0.24, 0.07, 0.01), Vec3(0.1, 0.1, 0.12))
                if helmet {
                    add(part.center + Vec3(0, 0.13, 0.01), Vec3(0.38, 0.12, 0.38), isTerrorist ? Vec3(0.4, 0.34, 0.24) : Vec3(0.18, 0.22, 0.28))
                } else if isTerrorist {
                    add(part.center + Vec3(0, 0.05, 0.01), Vec3(0.36, 0.2, 0.36), accent)
                    add(part.center + Vec3(0, -0.1, -0.02), Vec3(0.35, 0.12, 0.33), accent)
                } else {
                    add(part.center + Vec3(0, 0.15, 0), Vec3(0.36, 0.06, 0.36), Vec3(0.12, 0.12, 0.14))
                }
            case .chest:
                add(part.center, part.size, uniform)
                if armor > 0 { add(part.center + Vec3(0, 0, -0.01), part.size + Vec3(0.04, 0.02, 0.04), uniform * 0.62) }
            case .stomach:
                add(part.center, part.size, uniform * 0.9)
                add(part.center + Vec3(0, -0.07, 0), Vec3(part.size.x + 0.02, 0.06, part.size.z + 0.02), Vec3(0.18, 0.14, 0.1))
            case .arms:
                add(part.center, part.size, uniform * 0.95)
                add(part.center - Vec3(0, part.size.y / 2 - 0.05, 0), Vec3(0.15, 0.1, 0.17), skin)
            case .legs:
                add(part.center, part.size, isTerrorist ? Vec3(0.36, 0.3, 0.22) : Vec3(0.17, 0.2, 0.26))
                add(Vec3(part.center.x, 0.06, part.center.z - 0.02), Vec3(0.23, 0.12, 0.3), Vec3(0.12, 0.1, 0.08))
            }
        }
        return out
    }
}

/// Floating cube target of the aim training.
struct AimTarget {
    var position: Vec3
    var size: Float
    var startSize: Float
    var velocity: Vec3
    var age: Float = 0
    var lifetime: Float
    var spawnTime: Double

    var alive: Bool { age < lifetime }
    var currentSize: Float { startSize * (1 - 0.45 * min(1, age / lifetime)) * min(1, age * 8 + 0.2) }

    func intersect(origin: Vec3, direction: Vec3) -> Float? {
        let h = currentSize / 2
        return VoxelRaycast.intersect(origin: origin, direction: direction, boxMin: position - Vec3(repeating: h), boxMax: position + Vec3(repeating: h))
    }
}
