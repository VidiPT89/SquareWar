//
//  MathUtils.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import simd

typealias Vec2 = SIMD2<Float>
typealias Vec3 = SIMD3<Float>
typealias Vec4 = SIMD4<Float>
typealias Mat4 = simd_float4x4

nonisolated extension simd_float4x4 {
    static let identity = matrix_identity_float4x4

    /// Right-handed perspective projection with Metal's 0...1 depth range.
    static func perspective(fovY: Float, aspect: Float, near: Float, far: Float) -> Mat4 {
        let y = 1 / tan(fovY * 0.5)
        let x = y / aspect
        let z = far / (near - far)
        return Mat4(columns: (
            Vec4(x, 0, 0, 0),
            Vec4(0, y, 0, 0),
            Vec4(0, 0, z, -1),
            Vec4(0, 0, z * near, 0)
        ))
    }

    static func lookAt(eye: Vec3, target: Vec3, up: Vec3) -> Mat4 {
        let f = simd_normalize(target - eye)
        let s = simd_normalize(simd_cross(f, up))
        let u = simd_cross(s, f)
        return Mat4(columns: (
            Vec4(s.x, u.x, -f.x, 0),
            Vec4(s.y, u.y, -f.y, 0),
            Vec4(s.z, u.z, -f.z, 0),
            Vec4(-simd_dot(s, eye), -simd_dot(u, eye), simd_dot(f, eye), 1)
        ))
    }

    static func translation(_ t: Vec3) -> Mat4 {
        var m = Mat4.identity
        m.columns.3 = Vec4(t.x, t.y, t.z, 1)
        return m
    }

    static func scale(_ s: Vec3) -> Mat4 {
        Mat4(diagonal: Vec4(s.x, s.y, s.z, 1))
    }

    static func rotationX(_ a: Float) -> Mat4 {
        let c = cos(a), s = sin(a)
        return Mat4(columns: (Vec4(1, 0, 0, 0), Vec4(0, c, s, 0), Vec4(0, -s, c, 0), Vec4(0, 0, 0, 1)))
    }

    static func rotationY(_ a: Float) -> Mat4 {
        let c = cos(a), s = sin(a)
        return Mat4(columns: (Vec4(c, 0, -s, 0), Vec4(0, 1, 0, 0), Vec4(s, 0, c, 0), Vec4(0, 0, 0, 1)))
    }

    static func rotationZ(_ a: Float) -> Mat4 {
        let c = cos(a), s = sin(a)
        return Mat4(columns: (Vec4(c, s, 0, 0), Vec4(-s, c, 0, 0), Vec4(0, 0, 1, 0), Vec4(0, 0, 0, 1)))
    }
}

nonisolated enum MathX {
    static func clamp<T: Comparable>(_ v: T, _ lo: T, _ hi: T) -> T { min(max(v, lo), hi) }

    static func lerp(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * t }

    /// Frame-rate independent exponential approach.
    static func damp(_ current: Float, _ target: Float, rate: Float, dt: Float) -> Float {
        target + (current - target) * exp(-rate * dt)
    }

    static func damp(_ current: Vec3, _ target: Vec3, rate: Float, dt: Float) -> Vec3 {
        target + (current - target) * exp(-rate * dt)
    }

    /// Unit vector a camera with this yaw and pitch looks along (yaw 0 looks north, towards -Z).
    static func forward(yaw: Float, pitch: Float) -> Vec3 {
        Vec3(cos(pitch) * sin(yaw), sin(pitch), -cos(pitch) * cos(yaw))
    }

    static func right(yaw: Float) -> Vec3 {
        Vec3(cos(yaw), 0, sin(yaw))
    }

    static func smoothstep(_ e0: Float, _ e1: Float, _ x: Float) -> Float {
        let t = clamp((x - e0) / (e1 - e0), 0, 1)
        return t * t * (3 - 2 * t)
    }
}

/// Small deterministic pseudo random generator (xorshift), so textures and maps are identical on every run.
nonisolated struct SeededRandom: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed == 0 ? 0x9E3779B97F4A7C15 : seed }

    mutating func next() -> UInt64 {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return state
    }

    mutating func unit() -> Float { Float(next() % 1_000_000) / 1_000_000 }

    mutating func range(_ lo: Float, _ hi: Float) -> Float { lo + (hi - lo) * unit() }
    /// Random integer in 0..<n (0 when n is 0).
    mutating func int(_ n: Int) -> Int { n > 0 ? Int(next() % UInt64(n)) : 0 }
}

nonisolated enum Hash {
    static func int(_ x: Int, _ y: Int, _ z: Int = 0, seed: Int = 0) -> UInt32 {
        var h = UInt32(truncatingIfNeeded: x &* 374_761_393 &+ y &* 668_265_263 &+ z &* 2_147_483_647 &+ seed &* 1_274_126_177)
        h = (h ^ (h >> 13)) &* 1_274_126_177
        return h ^ (h >> 16)
    }

    static func unit(_ x: Int, _ y: Int, _ z: Int = 0, seed: Int = 0) -> Float {
        Float(int(x, y, z, seed: seed) % 10_000) / 10_000
    }
}
