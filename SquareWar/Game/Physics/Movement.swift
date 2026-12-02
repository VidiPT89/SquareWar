//
//  Movement.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation
import simd

/// What the player wants to do this tick.
struct MoveIntent {
    var forward: Float = 0
    var strafe: Float = 0
    var jump = false
    var crouch = false
    var walk = false
    var yaw: Float = 0
}

/// Events produced by a movement step, for sounds and damage.
struct MoveEvents {
    var jumped = false
    var landed = false
    var landingSpeed: Float = 0
    var stepDistance: Float = 0
    var climbing = false
}

/// Player body and classic FPS movement: ground friction, air strafing, limited bunny hopping,
/// crouching (and crouch jumps), step-up onto half blocks, collisions against the voxel grid.
struct PlayerBody {
    static let halfWidth: Float = 0.3
    static let standHeight: Float = 1.8
    static let crouchHeight: Float = 1.3
    static let standEye: Float = 1.62
    static let crouchEye: Float = 1.14
    static let gravity: Float = 20
    static let jumpSpeed: Float = 6.6
    static let stepHeight: Float = 0.55

    var position = Vec3.zero
    var velocity = Vec3.zero
    var onGround = false
    var crouched = false
    var crouchBlend: Float = 0
    var timeSinceLanding: Float = 1
    var consecutiveJumps = 0
    var jumpHeld = false
    /// Smoothed eye offset so steps and crouching do not snap the camera.
    var eyeSmoothing: Float = 0
    /// True while on a ladder.
    var climbing = false

    var height: Float { crouched ? Self.crouchHeight : Self.standHeight }
    var eyeHeight: Float { MathX.lerp(Self.standEye, Self.crouchEye, crouchBlend) }
    var eyePosition: Vec3 { position + Vec3(0, eyeHeight + eyeSmoothing, 0) }
    var horizontalSpeed: Float { simd_length(Vec2(velocity.x, velocity.z)) }

    mutating func step(intent: MoveIntent, maxSpeed: Float, dt: Float, world: World) -> MoveEvents {
        var events = MoveEvents()
        updateCrouch(wants: intent.crouch, world: world)
        crouchBlend = MathX.damp(crouchBlend, crouched ? 1 : 0, rate: 14, dt: dt)
        eyeSmoothing = MathX.damp(eyeSmoothing, 0, rate: 16, dt: dt)

        let forward = Vec3(sin(intent.yaw), 0, -cos(intent.yaw))
        let right = Vec3(cos(intent.yaw), 0, sin(intent.yaw))
        var wish = forward * intent.forward + right * intent.strafe
        let wishLength = simd_length(wish)
        if wishLength > 1 { wish /= wishLength }
        var wishSpeed = maxSpeed * min(1, wishLength)
        if crouched && onGround { wishSpeed *= 0.34 } else if intent.walk { wishSpeed *= 0.52 }
        let wishDir = wishLength > 0.001 ? simd_normalize(wish) : .zero
        let medium = Self.medium(at: position, height: height, world: world)
        if medium.water { wishSpeed *= 0.62 }

        timeSinceLanding += dt
        climbing = medium.ladder && !(intent.jump && !jumpHeld)
        if climbing {
            // On a ladder: forward climbs, back goes down, sideways moves along it.
            events.climbing = true
            velocity.y = intent.forward * 3.4
            if intent.forward == 0 { velocity.y = 0 }
            let side = right * intent.strafe * 2.2 + forward * max(0, intent.forward) * 0.8
            velocity.x = side.x
            velocity.z = side.z
            onGround = false
            consecutiveJumps = 0
        } else if onGround {
            if intent.jump && !jumpHeld {
                velocity.y = Self.jumpSpeed
                onGround = false
                events.jumped = true
                // Hopping again right after landing costs speed, so bunny hops stay limited.
                if timeSinceLanding < 0.3 {
                    consecutiveJumps += 1
                    let penalty = max(0.55, 1 - Float(consecutiveJumps) * 0.12)
                    velocity.x *= penalty
                    velocity.z *= penalty
                } else {
                    consecutiveJumps = 0
                }
                accelerate(wishDir, wishSpeed, accel: 2, dt: dt)
            } else {
                let ice = Self.standsOnIce(position, world: world)
                applyFriction(dt: dt, scale: ice ? 0.12 : 1)
                accelerate(wishDir, wishSpeed, accel: ice ? 1.6 : 9, dt: dt)
            }
        } else {
            airAccelerate(wishDir, wishSpeed, dt: dt)
            velocity.y -= Self.gravity * dt * (medium.water ? 0.45 : 1)
            velocity.y = max(velocity.y, medium.water ? -4 : -40)
        }
        jumpHeld = intent.jump

        // Never faster than a bit over the weapon's speed on the ground.
        let h = Vec2(velocity.x, velocity.z)
        let cap = maxSpeed * 1.35
        if simd_length(h) > cap {
            let scaled = simd_normalize(h) * cap
            velocity.x = scaled.x
            velocity.z = scaled.y
        }

        let before = position
        let wasOnGround = onGround
        let fallSpeed = -velocity.y
        moveAndCollide(dt: dt, world: world, wasOnGround: wasOnGround)
        if onGround && !wasOnGround {
            events.landed = true
            events.landingSpeed = fallSpeed
            timeSinceLanding = 0
        }
        if onGround {
            events.stepDistance = simd_length(Vec2(position.x - before.x, position.z - before.z))
        }
        return events
    }

    private mutating func applyFriction(dt: Float, scale: Float = 1) {
        let speed = horizontalSpeed
        guard speed > 0.0001 else { velocity.x = 0; velocity.z = 0; return }
        let control = max(speed, 2.2)
        let drop = control * 5.4 * dt * scale
        let newSpeed = max(0, speed - drop) / speed
        velocity.x *= newSpeed
        velocity.z *= newSpeed
    }

    private mutating func accelerate(_ dir: Vec3, _ wishSpeed: Float, accel: Float, dt: Float) {
        guard wishSpeed > 0 else { return }
        let current = velocity.x * dir.x + velocity.z * dir.z
        let add = wishSpeed - current
        guard add > 0 else { return }
        let amount = min(accel * wishSpeed * dt, add)
        velocity.x += dir.x * amount
        velocity.z += dir.z * amount
    }

    private mutating func airAccelerate(_ dir: Vec3, _ wishSpeed: Float, dt: Float) {
        guard wishSpeed > 0 else { return }
        let capped = min(wishSpeed, 0.8)
        let current = velocity.x * dir.x + velocity.z * dir.z
        let add = capped - current
        guard add > 0 else { return }
        let amount = min(12 * wishSpeed * dt, add)
        velocity.x += dir.x * amount
        velocity.z += dir.z * amount
    }

    private mutating func updateCrouch(wants: Bool, world: World) {
        if wants && !crouched {
            crouched = true
            if !onGround {
                // Tucking the legs in the air: the head stays put, the feet come up.
                let delta = Self.standHeight - Self.crouchHeight
                let raised = position + Vec3(0, delta, 0)
                if !Self.overlaps(raised, height: Self.crouchHeight, world: world) {
                    position = raised
                    eyeSmoothing -= delta
                }
            }
        } else if !wants && crouched {
            if onGround {
                if !Self.overlaps(position, height: Self.standHeight, world: world) { crouched = false }
            } else {
                let delta = Self.standHeight - Self.crouchHeight
                let lowered = position - Vec3(0, delta, 0)
                if !Self.overlaps(lowered, height: Self.standHeight, world: world) {
                    position = lowered
                    eyeSmoothing += delta
                    crouched = false
                } else if !Self.overlaps(position, height: Self.standHeight, world: world) {
                    crouched = false
                }
            }
        }
    }

    private mutating func moveAndCollide(dt: Float, world: World, wasOnGround: Bool) {
        let motion = velocity * dt
        // Vertical first, then each horizontal axis with step-up onto half blocks.
        if motion.y != 0 {
            if moveAxis(1, motion.y, world: world) {
                if motion.y < 0 { onGround = true }
                velocity.y = 0
            } else {
                onGround = false
            }
        }
        let canStep = wasOnGround || onGround
        for axis in [0, 2] {
            let amount = motion[axis]
            guard amount != 0 else { continue }
            let saved = position
            guard moveAxis(axis, amount, world: world) else { continue }
            if canStep {
                let blocked = position
                let raised = saved + Vec3(0, Self.stepHeight, 0)
                if !Self.overlaps(raised, height: height, world: world) {
                    position = raised
                    if !moveAxis(axis, amount, world: world) {
                        _ = moveAxis(1, -Self.stepHeight, world: world)
                        eyeSmoothing -= position.y - saved.y
                        continue
                    }
                }
                position = blocked
            }
            velocity[axis] = 0
        }
        let grounded = Self.overlaps(position - Vec3(0, 0.03, 0), height: height, world: world)
        if grounded && velocity.y <= 0 {
            onGround = true
            velocity.y = 0
        } else if !grounded && velocity.y <= 0 {
            // Stick to the ground when walking down half blocks, fall off real ledges.
            if wasOnGround && Self.overlaps(position - Vec3(0, 0.56, 0), height: height, world: world) {
                let saved = position
                _ = moveAxis(1, -0.56, world: world)
                onGround = true
                velocity.y = 0
                eyeSmoothing -= position.y - saved.y
            } else {
                onGround = false
            }
        }
    }

    /// Moves along one axis and pushes back out of any solid block. Returns true on contact.
    private mutating func moveAxis(_ axis: Int, _ amount: Float, world: World) -> Bool {
        guard amount != 0 else { return false }
        position[axis] += amount
        let hw = Self.halfWidth
        let h = height
        var collided = false
        let minP = Vec3(position.x - hw, position.y, position.z - hw)
        let maxP = Vec3(position.x + hw, position.y + h, position.z + hw)
        let x0 = Int(floor(minP.x)), x1 = Int(floor(maxP.x - 0.0001))
        let y0 = Int(floor(minP.y)), y1 = Int(floor(maxP.y - 0.0001))
        let z0 = Int(floor(minP.z)), z1 = Int(floor(maxP.z - 0.0001))
        for y in y0...y1 {
            for z in z0...z1 {
                for x in x0...x1 {
                    guard let box = Self.blockBox(x, y, z, world: world) else { continue }
                    let lo = Vec3(position.x - hw, position.y, position.z - hw)
                    let hi = Vec3(position.x + hw, position.y + h, position.z + hw)
                    guard lo.x < box.max.x && hi.x > box.min.x && lo.y < box.max.y && hi.y > box.min.y && lo.z < box.max.z && hi.z > box.min.z else { continue }
                    collided = true
                    let eps: Float = 0.0005
                    if axis == 1 {
                        position.y = amount > 0 ? box.min.y - h - eps : box.max.y + eps
                    } else if amount > 0 {
                        position[axis] = box.min[axis] - hw - eps
                    } else {
                        position[axis] = box.max[axis] + hw + eps
                    }
                }
            }
        }
        return collided
    }

    /// Whether the body touches a ladder or stands in water.
    static func medium(at p: Vec3, height: Float, world: World) -> (ladder: Bool, water: Bool) {
        let hw = halfWidth - 0.05
        var ladder = false, water = false
        for y in Int(floor(p.y + 0.1))...Int(floor(p.y + height * 0.6)) {
            for z in Int(floor(p.z - hw))...Int(floor(p.z + hw)) {
                for x in Int(floor(p.x - hw))...Int(floor(p.x + hw)) {
                    let info = world.block(x, y, z).info
                    if info.climbable { ladder = true }
                    if info.liquid && y == Int(floor(p.y + 0.1)) { water = true }
                }
            }
        }
        return (ladder, water)
    }

    static func standsOnIce(_ p: Vec3, world: World) -> Bool {
        world.block(Int(floor(p.x)), Int(floor(p.y - 0.05)), Int(floor(p.z))).info.slippery
    }

    static func blockBox(_ x: Int, _ y: Int, _ z: Int, world: World) -> (min: Vec3, max: Vec3)? {
        let info = world.block(x, y, z).info
        guard info.solid else { return nil }
        let top: Float = info.shape == .slab ? 0.5 : 1
        return (Vec3(Float(x), Float(y), Float(z)), Vec3(Float(x + 1), Float(y) + top, Float(z + 1)))
    }

    static func overlaps(_ p: Vec3, height: Float, world: World) -> Bool {
        let hw = halfWidth
        let lo = Vec3(p.x - hw, p.y, p.z - hw), hi = Vec3(p.x + hw, p.y + height, p.z + hw)
        for y in Int(floor(lo.y))...Int(floor(hi.y - 0.0001)) {
            for z in Int(floor(lo.z))...Int(floor(hi.z - 0.0001)) {
                for x in Int(floor(lo.x))...Int(floor(hi.x - 0.0001)) {
                    guard let box = blockBox(x, y, z, world: world) else { continue }
                    if lo.x < box.max.x && hi.x > box.min.x && lo.y < box.max.y && hi.y > box.min.y && lo.z < box.max.z && hi.z > box.min.z { return true }
                }
            }
        }
        return false
    }
}
