//
//  Particles.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import simd

/// A small cube flying through the world: debris, sparks, shell casings, fire, smoke puffs.
struct Particle {
    var position: Vec3
    var velocity: Vec3
    var color: Vec3
    var size: Float
    var life: Float
    var maxLife: Float
    var gravity: Float = 14
    var drag: Float = 0.4
    var emissive = false
    var translucent = false
    var grows: Float = 0
    var spin: Float = 0
    var collides = true
}

/// Bullet hole on a block face.
struct Decal {
    var position: Vec3
    var normal: SIMD3<Int>
    var block: BlockPos
    var size: Float
    var color: Vec3
}

/// Bright streak from the muzzle to the impact.
struct Tracer {
    var start: Vec3
    var end: Vec3
    var life: Float
}

/// Owns and simulates every visual effect.
struct EffectsSystem {
    var particles: [Particle] = []
    var decals: [Decal] = []
    var tracers: [Tracer] = []
    var maxParticles = 1400
    var quality: Float = 1
    private var rng = SeededRandom(seed: 1234)

    mutating func random(_ lo: Float, _ hi: Float) -> Float { rng.range(lo, hi) }

    mutating func randomDirection() -> Vec3 {
        var v = Vec3(rng.range(-1, 1), rng.range(-1, 1), rng.range(-1, 1))
        if simd_length(v) < 0.01 { v = Vec3(0, 1, 0) }
        return simd_normalize(v)
    }

    private func scaled(_ n: Int) -> Int { max(1, Int(Float(n) * quality)) }

    mutating func add(_ p: Particle) {
        if particles.count >= maxParticles { particles.removeFirst(particles.count - maxParticles + 1) }
        particles.append(p)
    }

    // MARK: Emitters

    mutating func impact(at point: Vec3, normal: Vec3, color: Vec3, material: SurfaceMaterial) {
        let count = scaled(material == .glass ? 4 : 7)
        for _ in 0..<count {
            let dir = simd_normalize(normal * 1.4 + randomDirection())
            add(Particle(position: point + normal * 0.03, velocity: dir * random(1.5, 4.5), color: color * random(0.75, 1.1),
                         size: random(0.04, 0.09), life: random(0.35, 0.8), maxLife: 0.8))
        }
        if material == .metal || material == .stone {
            for _ in 0..<scaled(3) {
                let dir = simd_normalize(normal + randomDirection() * 0.8)
                add(Particle(position: point + normal * 0.03, velocity: dir * random(4, 8), color: Vec3(1, 0.8, 0.4), size: 0.03,
                             life: random(0.1, 0.25), maxLife: 0.25, gravity: 6, emissive: true))
            }
        }
        add(Particle(position: point + normal * 0.08, velocity: normal * 0.6 + Vec3(0, 0.3, 0), color: color * 0.9 + Vec3(repeating: 0.1),
                     size: 0.16, life: 0.6, maxLife: 0.6, gravity: -0.2, drag: 2, translucent: true, grows: 0.5, collides: false))
    }

    mutating func blood(at point: Vec3, direction: Vec3, headshot: Bool) {
        for _ in 0..<scaled(headshot ? 12 : 6) {
            let dir = simd_normalize(direction + randomDirection() * 0.7)
            add(Particle(position: point, velocity: dir * random(1, 4), color: Vec3(0.55, 0.05, 0.04) * random(0.8, 1.2),
                         size: random(0.04, 0.08), life: random(0.3, 0.7), maxLife: 0.7))
        }
    }

    mutating func blockBreak(_ block: BlockPos, color: Vec3, glass: Bool) {
        for _ in 0..<scaled(glass ? 18 : 14) {
            let p = block.center + Vec3(random(-0.45, 0.45), random(-0.45, 0.45), random(-0.45, 0.45))
            add(Particle(position: p, velocity: randomDirection() * random(1, 4) + Vec3(0, 1.5, 0), color: color * random(0.8, 1.15),
                         size: glass ? random(0.05, 0.12) : random(0.08, 0.18), life: random(0.8, 1.6), maxLife: 1.6,
                         translucent: glass))
        }
        decals.removeAll { $0.block == block }
    }

    mutating func explosion(at p: Vec3) {
        for _ in 0..<scaled(40) {
            let dir = randomDirection()
            add(Particle(position: p + dir * 0.2, velocity: dir * random(3, 9) + Vec3(0, 2, 0), color: Vec3(1, random(0.45, 0.8), 0.15),
                         size: random(0.14, 0.32), life: random(0.25, 0.6), maxLife: 0.6, gravity: -1, drag: 3, emissive: true, grows: -0.3, collides: false))
        }
        for _ in 0..<scaled(26) {
            let dir = randomDirection()
            add(Particle(position: p + dir * 0.4, velocity: dir * random(1, 3) + Vec3(0, 1.5, 0), color: Vec3(repeating: random(0.2, 0.38)),
                         size: random(0.4, 0.8), life: random(1.5, 2.8), maxLife: 2.8, gravity: -0.6, drag: 1.5, translucent: true, grows: 0.6, collides: false))
        }
        for _ in 0..<scaled(20) {
            let dir = simd_normalize(randomDirection() + Vec3(0, 0.8, 0))
            add(Particle(position: p, velocity: dir * random(5, 11), color: Vec3(0.28, 0.24, 0.2), size: random(0.06, 0.14),
                         life: random(1, 2), maxLife: 2))
        }
    }

    /// A tongue of flame rising from burning ground.
    mutating func flame(at p: Vec3) {
        add(Particle(position: p, velocity: Vec3(random(-0.3, 0.3), random(1.2, 2.6), random(-0.3, 0.3)), color: Vec3(1, random(0.35, 0.75), 0.1),
                     size: random(0.12, 0.24), life: random(0.3, 0.6), maxLife: 0.6, gravity: -1.5, drag: 1.2, emissive: true, grows: -0.35, collides: false))
    }

    /// Steam and embers when a fire goes out.
    mutating func extinguish(at p: Vec3) {
        for _ in 0..<scaled(14) {
            let dir = simd_normalize(randomDirection() + Vec3(0, 1.2, 0))
            add(Particle(position: p + Vec3(0, 0.2, 0), velocity: dir * random(0.6, 1.8), color: Vec3(repeating: random(0.55, 0.75)),
                         size: random(0.3, 0.6), life: random(0.8, 1.6), maxLife: 1.6, gravity: -0.8, drag: 1.5, translucent: true, grows: 0.5, collides: false))
        }
    }

    mutating func flash(at p: Vec3) {
        for _ in 0..<scaled(24) {
            let dir = randomDirection()
            add(Particle(position: p, velocity: dir * random(4, 10), color: Vec3(1, 1, 0.95), size: random(0.05, 0.12),
                         life: random(0.1, 0.35), maxLife: 0.35, gravity: 0, drag: 4, emissive: true, collides: false))
        }
    }

    mutating func shell(from p: Vec3, right: Vec3, up: Vec3, big: Bool) {
        guard quality > 0.3 else { return }
        let v = right * random(1.5, 2.6) + up * random(1.2, 2.2)
        add(Particle(position: p, velocity: v, color: big ? Vec3(0.75, 0.15, 0.1) : Vec3(0.85, 0.65, 0.25),
                     size: big ? 0.05 : 0.035, life: 1.6, maxLife: 1.6, gravity: 16, drag: 0.2, spin: random(5, 15)))
    }

    mutating func addDecal(_ decal: Decal) {
        decals.append(decal)
        if decals.count > 260 { decals.removeFirst(decals.count - 260) }
    }

    mutating func addTracer(from a: Vec3, to b: Vec3) {
        tracers.append(Tracer(start: a, end: b, life: 0.07))
    }

    // MARK: Simulation

    mutating func update(dt: Float, world: World) {
        var i = 0
        while i < particles.count {
            var p = particles[i]
            p.life -= dt
            if p.life <= 0 {
                particles.swapAt(i, particles.count - 1)
                particles.removeLast()
                continue
            }
            p.velocity.y -= p.gravity * dt
            p.velocity *= max(0, 1 - p.drag * dt)
            var next = p.position + p.velocity * dt
            if p.collides && world.isSolid(Int(floor(next.x)), Int(floor(next.y)), Int(floor(next.z))) {
                if world.isSolid(Int(floor(p.position.x)), Int(floor(next.y)), Int(floor(p.position.z))) {
                    p.velocity.y = -p.velocity.y * 0.25
                    p.velocity.x *= 0.5
                    p.velocity.z *= 0.5
                } else {
                    p.velocity.x = -p.velocity.x * 0.3
                    p.velocity.z = -p.velocity.z * 0.3
                }
                next = p.position
                p.spin *= 0.5
            }
            p.position = next
            p.size = max(0.01, p.size + p.grows * dt)
            particles[i] = p
            i += 1
        }
        for j in tracers.indices { tracers[j].life -= dt }
        tracers.removeAll { $0.life <= 0 }
    }

    // MARK: Drawing

    func instances(world: World, time: Float, opaque: inout [CubeInstance], translucent: inout [CubeInstance]) {
        for p in particles {
            let fade = min(1, p.life / (p.maxLife * 0.4))
            let light = p.emissive ? 1 : world.brightness(at: p.position)
            var model = Mat4.translation(p.position)
            if p.spin != 0 { model = model * .rotationY(time * p.spin) * .rotationX(time * p.spin * 0.7) }
            model = model * .scale(Vec3(repeating: p.size * (p.translucent ? 1 : max(0.35, fade))))
            let color = Vec4(ColorSpace.linear(p.color), p.translucent ? 0.5 * fade : 1)
            let instance = CubeInstance(model: model, color: color, light: light, emissive: p.emissive)
            if p.translucent || (p.emissive && fade < 1) {
                translucent.append(CubeInstance(model: model, color: Vec4(color.x, color.y, color.z, p.translucent ? color.w : fade), light: light, emissive: p.emissive))
            } else {
                opaque.append(instance)
            }
        }
        for d in decals {
            let n = Vec3(Float(d.normal.x), Float(d.normal.y), Float(d.normal.z))
            let size = Vec3(d.normal.x != 0 ? 0.004 : d.size, d.normal.y != 0 ? 0.004 : d.size, d.normal.z != 0 ? 0.004 : d.size)
            let light = world.brightness(at: d.position + n * 0.3)
            opaque.append(.box(center: d.position + n * 0.004, size: size, color: Vec4(ColorSpace.linear(d.color), 1), light: light))
        }
        for t in tracers {
            let d = t.end - t.start
            let len = simd_length(d)
            guard len > 0.1 else { continue }
            let dir = d / len
            let mid = t.start + d * 0.5
            translucent.append(CubeInstance(model: Self.aligned(center: mid, direction: dir, size: Vec3(0.022, 0.022, len)),
                                            color: Vec4(1, 0.85, 0.5, min(1, t.life / 0.05) * 0.75), emissive: true))
        }
    }

    /// Box whose local Z axis points along `direction`.
    static func aligned(center: Vec3, direction: Vec3, size: Vec3) -> Mat4 {
        let z = simd_normalize(direction)
        let reference = abs(z.y) > 0.95 ? Vec3(1, 0, 0) : Vec3(0, 1, 0)
        let x = simd_normalize(simd_cross(reference, z))
        let y = simd_cross(z, x)
        let rotation = Mat4(columns: (Vec4(x, 0), Vec4(y, 0), Vec4(z, 0), Vec4(0, 0, 0, 1)))
        return .translation(center) * rotation * .scale(size)
    }
}
