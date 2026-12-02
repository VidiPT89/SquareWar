//
//  RenderTypes.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import simd

/// Matches `Uniforms` in Shaders.metal.
nonisolated struct Uniforms {
    var viewProj = Mat4.identity
    var invViewProj = Mat4.identity
    var camPos = Vec4.zero
    var horizon = Vec4.zero
    var zenith = Vec4.zero
    var sunDir = Vec4.zero
    var sunColor = Vec4.zero
    var params = Vec4.zero
}

/// Matches `CubeInstance` in Shaders.metal: one box drawn with the shared cube mesh.
nonisolated struct CubeInstance {
    var model: Mat4
    var color: Vec4
    var params: Vec4

    /// - Parameters:
    ///   - light: brightness multiplier (world light at the box)
    ///   - emissive: ignores lighting
    ///   - texture: optional texture layer
    ///   - fog: fades with distance like the world
    init(model: Mat4, color: Vec4, light: Float = 1, emissive: Bool = false, texture: Texture? = nil, fog: Bool = true) {
        self.model = model
        self.color = color
        self.params = Vec4(light, emissive ? 1 : 0, texture.map { Float($0.rawValue) } ?? -1, fog ? 1 : 0)
    }

    /// Axis-aligned box from its centre and size.
    static func box(center: Vec3, size: Vec3, color: Vec4, light: Float = 1, emissive: Bool = false, texture: Texture? = nil) -> CubeInstance {
        CubeInstance(model: .translation(center) * .scale(size), color: color, light: light, emissive: emissive, texture: texture)
    }
}

/// Where the camera is and how it looks.
nonisolated struct CameraState {
    var position = Vec3.zero
    var yaw: Float = 0
    var pitch: Float = 0
    var roll: Float = 0
    var fovY: Float = 70 * .pi / 180

    var forward: Vec3 { MathX.forward(yaw: yaw, pitch: pitch) }

    var viewMatrix: Mat4 {
        let look = Mat4.lookAt(eye: position, target: position + forward, up: Vec3(0, 1, 0))
        return roll == 0 ? look : Mat4.rotationZ(roll) * look
    }
}

/// Everything the renderer draws in one frame, produced by the menu showcase or by a match.
struct FrameData {
    var camera = CameraState()
    var world: World?
    var opaque: [CubeInstance] = []
    var translucent: [CubeInstance] = []
    var viewModel: [CubeInstance] = []
    var viewModelFOV: Float = 62 * .pi / 180
    var viewDistance: Float = 140
    var exposure: Float = 1
    var nightVision: Float = 0
    var aoStrength: Float = 1
    var directional: Float = 1
    var time: Float = 0
}

/// Produces the frame the renderer draws. Called once per display refresh on the main thread.
protocol FrameDriver: AnyObject {
    func frame(dt: Float, aspect: Float) -> FrameData
    /// Called once the world of the frame has been meshed and is on screen.
    func worldDidLoad()
}

extension FrameDriver {
    func worldDidLoad() {}
}

nonisolated enum ColorSpace {
    /// sRGB colour to the linear values the shaders work in.
    static func linear(_ c: Vec3) -> Vec3 { Vec3(pow(c.x, 2.2), pow(c.y, 2.2), pow(c.z, 2.2)) }
    static func linear(_ r: Float, _ g: Float, _ b: Float, _ a: Float = 1) -> Vec4 { Vec4(pow(r, 2.2), pow(g, 2.2), pow(b, 2.2), a) }
}
