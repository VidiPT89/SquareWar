//
//  Renderer.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import MetalKit
import QuartzCore

/// Draws the sky, the voxel world, entities, translucent effects and the weapon in hand.
final class Renderer: NSObject, MTKViewDelegate {
    static let sampleCount = 4

    let device: MTLDevice
    private let queue: MTLCommandQueue
    private var skyPipeline: MTLRenderPipelineState?
    private var worldPipeline: MTLRenderPipelineState?
    private var worldTranslucentPipeline: MTLRenderPipelineState?
    private var cubePipeline: MTLRenderPipelineState?
    private var cubeTranslucentPipeline: MTLRenderPipelineState?
    private var depthWrite: MTLDepthStencilState?
    private var depthRead: MTLDepthStencilState?
    private var depthAlways: MTLDepthStencilState?
    private var atlas: MTLTexture?
    private var sampler: MTLSamplerState?
    private var worldData: [ObjectIdentifier: WorldRenderData] = [:]
    private var lastTime = CACurrentMediaTime()
    weak var driver: FrameDriver?
    /// Called with the measured frame rate about twice a second.
    var onFPS: ((Int) -> Void)?
    private var fpsFrames = 0
    private var fpsTime: CFTimeInterval = 0
    /// Cube instances go into one of these each frame, reused once the GPU is done with it:
    /// a new buffer every frame cost an allocation per draw as soon as particles and decals piled up.
    private var instanceBuffers: [MTLBuffer?] = Array(repeating: nil, count: Renderer.framesInFlight)
    private var instanceSlot = 0
    private var instanceOffset = 0
    private let inFlight = DispatchSemaphore(value: Renderer.framesInFlight)
    static let framesInFlight = 3

    init?(device: MTLDevice?) {
        guard let device, let queue = device.makeCommandQueue() else { return nil }
        self.device = device
        self.queue = queue
        super.init()
        buildPipelines()
        atlas = TextureAtlas.make(device: device, queue: queue)
        sampler = TextureAtlas.makeSampler(device: device)
    }

    static let colorFormat: MTLPixelFormat = .bgra8Unorm_srgb
    static let depthFormat: MTLPixelFormat = .depth32Float

    private func buildPipelines() {
        guard let library = device.makeDefaultLibrary() else { return }
        func pipeline(_ vertex: String, _ fragment: String, blended: Bool) -> MTLRenderPipelineState? {
            let d = MTLRenderPipelineDescriptor()
            d.vertexFunction = library.makeFunction(name: vertex)
            d.fragmentFunction = library.makeFunction(name: fragment)
            d.colorAttachments[0].pixelFormat = Self.colorFormat
            d.depthAttachmentPixelFormat = Self.depthFormat
            d.rasterSampleCount = Self.sampleCount
            if blended {
                let c = d.colorAttachments[0]
                c?.isBlendingEnabled = true
                c?.rgbBlendOperation = .add
                c?.alphaBlendOperation = .add
                c?.sourceRGBBlendFactor = .sourceAlpha
                c?.destinationRGBBlendFactor = .oneMinusSourceAlpha
                c?.sourceAlphaBlendFactor = .one
                c?.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            }
            return try? device.makeRenderPipelineState(descriptor: d)
        }
        skyPipeline = pipeline("sky_vertex", "sky_fragment", blended: false)
        worldPipeline = pipeline("world_vertex", "world_fragment", blended: false)
        worldTranslucentPipeline = pipeline("world_vertex", "world_fragment", blended: true)
        cubePipeline = pipeline("cube_vertex", "cube_fragment", blended: false)
        cubeTranslucentPipeline = pipeline("cube_vertex", "cube_fragment", blended: true)

        let write = MTLDepthStencilDescriptor()
        write.depthCompareFunction = .less
        write.isDepthWriteEnabled = true
        depthWrite = device.makeDepthStencilState(descriptor: write)
        let read = MTLDepthStencilDescriptor()
        read.depthCompareFunction = .less
        read.isDepthWriteEnabled = false
        depthRead = device.makeDepthStencilState(descriptor: read)
        let always = MTLDepthStencilDescriptor()
        always.depthCompareFunction = .always
        always.isDepthWriteEnabled = false
        depthAlways = device.makeDepthStencilState(descriptor: always)
    }

    /// GPU data for a world, created and meshed on first use.
    func renderData(for world: World) -> WorldRenderData {
        let key = ObjectIdentifier(world)
        if let existing = worldData[key] { return existing }
        let data = WorldRenderData(device: device, world: world)
        worldData = [key: data]
        Task { await data.buildAll() }
        return data
    }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        let now = CACurrentMediaTime()
        let dt = Float(min(0.1, now - lastTime))
        lastTime = now
        countFPS(now)
        let size = view.drawableSize
        guard size.width > 0, size.height > 0, let driver else { return }
        let aspect = Float(size.width / size.height)
        let frame = driver.frame(dt: dt, aspect: aspect)

        guard let pass = view.currentRenderPassDescriptor,
              let drawable = view.currentDrawable,
              let buffer = queue.makeCommandBuffer() else { return }
        beginInstances(for: frame, buffer: buffer)
        encode(frame, pass: pass, size: size, buffer: buffer, driver: driver)
        buffer.present(drawable)
        buffer.commit()
    }

    /// Waits until the GPU has finished with the oldest instance buffer, then makes it large enough
    /// for every cube of this frame. The command buffer frees the slot again when it completes.
    private func beginInstances(for frame: FrameData, buffer: MTLCommandBuffer) {
        inFlight.wait()
        let semaphore = inFlight
        buffer.addCompletedHandler { _ in semaphore.signal() }
        instanceSlot = (instanceSlot + 1) % Self.framesInFlight
        instanceOffset = 0
        let groups = [frame.opaque.count, frame.translucent.count, frame.viewModel.count, frame.viewModel.count]
        let needed = groups.reduce(0) { $0 + Self.aligned($1 * MemoryLayout<CubeInstance>.stride) }
        if (instanceBuffers[instanceSlot]?.length ?? 0) < needed {
            // Room to grow, so a burst of particles does not reallocate frame after frame.
            instanceBuffers[instanceSlot] = device.makeBuffer(length: max(64 * 1024, needed * 3 / 2), options: .storageModeShared)
        }
    }

    private static func aligned(_ length: Int) -> Int { (length + 255) & ~255 }

    /// Records one frame into a command buffer.
    private func encode(_ frame: FrameData, pass: MTLRenderPassDescriptor, size: CGSize, buffer: MTLCommandBuffer, driver: FrameDriver?) {
        guard let encoder = buffer.makeRenderCommandEncoder(descriptor: pass) else { return }
        let aspect = Float(size.width / size.height)
        let world = frame.world
        let sky = world?.sky ?? SkyStyle(zenith: Vec3(0.2, 0.3, 0.5), horizon: Vec3(0.7, 0.7, 0.7), sunColor: Vec3(1, 1, 1),
                                         sunDirection: Vec3(0, 1, 0), ambient: 0.5, cloudiness: 0)
        let projection = Mat4.perspective(fovY: frame.camera.fovY, aspect: aspect, near: 0.05, far: 900)
        let viewProj = projection * frame.camera.viewMatrix
        var uniforms = Uniforms()
        uniforms.viewProj = viewProj
        uniforms.invViewProj = viewProj.inverse
        uniforms.camPos = Vec4(frame.camera.position, frame.time)
        let horizon = ColorSpace.linear(sky.horizon)
        let zenith = ColorSpace.linear(sky.zenith)
        uniforms.horizon = Vec4(horizon, frame.viewDistance * 0.45)
        uniforms.zenith = Vec4(zenith, frame.viewDistance)
        uniforms.sunDir = Vec4(simd_normalize(sky.sunDirection), frame.aoStrength)
        uniforms.sunColor = Vec4(ColorSpace.linear(sky.sunColor), sky.ambient)
        uniforms.params = Vec4(sky.cloudiness, frame.exposure, frame.nightVision, frame.directional)

        encoder.setFrontFacing(.counterClockwise)
        encoder.setCullMode(.back)
        let fullDepth = MTLViewport(originX: 0, originY: 0, width: Double(size.width), height: Double(size.height), znear: 0.02, zfar: 1)
        encoder.setViewport(fullDepth)

        // Sky
        if let skyPipeline {
            encoder.setRenderPipelineState(skyPipeline)
            encoder.setDepthStencilState(depthAlways)
            encoder.setFragmentBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 1)
            encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        }

        encoder.setFragmentTexture(atlas, index: 0)
        encoder.setFragmentSamplerState(sampler, index: 0)
        encoder.setVertexBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 1)
        encoder.setFragmentBytes(&uniforms, length: MemoryLayout<Uniforms>.stride, index: 1)

        // World, opaque
        var visible: [(ChunkGPU, Float)] = []
        if let world {
            let data = renderData(for: world)
            data.refreshDirty()
            if data.isReady { driver?.worldDidLoad() }
            let planes = Self.frustumPlanes(viewProj)
            let cam = frame.camera.position
            let maxDistance = frame.viewDistance + 24
            for chunk in data.chunks.values {
                let center = (chunk.minCorner + chunk.maxCorner) * 0.5
                let dist = simd_distance(center, cam)
                if dist > maxDistance { continue }
                if !Self.boxVisible(chunk.minCorner, chunk.maxCorner, planes) { continue }
                visible.append((chunk, dist))
            }
            if let worldPipeline {
                encoder.setRenderPipelineState(worldPipeline)
                encoder.setDepthStencilState(depthWrite)
                for (chunk, _) in visible where chunk.opaqueCount > 0 {
                    guard let vb = chunk.opaqueVertices, let ib = chunk.opaqueIndices else { continue }
                    encoder.setVertexBuffer(vb, offset: 0, index: 0)
                    encoder.drawIndexedPrimitives(type: .triangle, indexCount: chunk.opaqueCount, indexType: .uint32, indexBuffer: ib, indexBufferOffset: 0)
                }
            }
        }

        // Entities, particles, decals
        drawCubes(frame.opaque, encoder: encoder, pipeline: cubePipeline, depth: depthWrite)

        // Glass, far to near
        if let worldTranslucentPipeline {
            encoder.setRenderPipelineState(worldTranslucentPipeline)
            encoder.setDepthStencilState(depthRead)
            encoder.setCullMode(.none)
            for (chunk, _) in visible.sorted(by: { $0.1 > $1.1 }) where chunk.translucentCount > 0 {
                guard let vb = chunk.translucentVertices, let ib = chunk.translucentIndices else { continue }
                encoder.setVertexBuffer(vb, offset: 0, index: 0)
                encoder.drawIndexedPrimitives(type: .triangle, indexCount: chunk.translucentCount, indexType: .uint32, indexBuffer: ib, indexBufferOffset: 0)
            }
            encoder.setCullMode(.back)
        }

        // Smoke, tracers, flashes
        drawCubes(frame.translucent, encoder: encoder, pipeline: cubeTranslucentPipeline, depth: depthRead)

        // Weapon in hand: its own projection, drawn in front of everything.
        if !frame.viewModel.isEmpty {
            var vm = uniforms
            let vmProjection = Mat4.perspective(fovY: frame.viewModelFOV, aspect: aspect, near: 0.01, far: 10)
            vm.viewProj = vmProjection
            vm.camPos = Vec4(0, 0, 0, frame.time)
            encoder.setViewport(MTLViewport(originX: 0, originY: 0, width: Double(size.width), height: Double(size.height), znear: 0, zfar: 0.02))
            encoder.setVertexBytes(&vm, length: MemoryLayout<Uniforms>.stride, index: 1)
            encoder.setFragmentBytes(&vm, length: MemoryLayout<Uniforms>.stride, index: 1)
            let solid = frame.viewModel.filter { $0.color.w >= 0.99 }
            let glow = frame.viewModel.filter { $0.color.w < 0.99 }
            drawCubes(solid, encoder: encoder, pipeline: cubePipeline, depth: depthWrite)
            drawCubes(glow, encoder: encoder, pipeline: cubeTranslucentPipeline, depth: depthRead)
        }

        encoder.endEncoding()
    }

    /// Draws frames from a driver into an offscreen image, once the world is meshed.
    /// Used for screenshots and for timing frames without a window.
    func renderOffscreen(_ driver: FrameDriver, width: Int, height: Int, warmup: Int = 1, dt: Float = 1 / 60) async -> (image: CGImage?, gpuMilliseconds: Double) {
        let aspect = Float(width) / Float(height)
        if let world = driver.frame(dt: 0, aspect: aspect).world {
            let data = renderData(for: world)
            if !data.isReady { await data.buildAll() }
        }
        driver.worldDidLoad()
        func texture(_ format: MTLPixelFormat, samples: Int, usage: MTLTextureUsage, storage: MTLStorageMode) -> MTLTexture? {
            let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: width, height: height, mipmapped: false)
            d.textureType = samples > 1 ? .type2DMultisample : .type2D
            d.sampleCount = samples
            d.usage = usage
            d.storageMode = storage
            return device.makeTexture(descriptor: d)
        }
        guard let msaa = texture(Self.colorFormat, samples: Self.sampleCount, usage: .renderTarget, storage: .private),
              let depth = texture(Self.depthFormat, samples: Self.sampleCount, usage: .renderTarget, storage: .private),
              let resolve = texture(Self.colorFormat, samples: 1, usage: [.renderTarget, .shaderRead], storage: .shared) else { return (nil, 0) }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = msaa
        pass.colorAttachments[0].resolveTexture = resolve
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .multisampleResolve
        pass.depthAttachment.texture = depth
        pass.depthAttachment.loadAction = .clear
        pass.depthAttachment.storeAction = .dontCare
        pass.depthAttachment.clearDepth = 1
        let size = CGSize(width: width, height: height)
        var total: Double = 0
        for _ in 0..<max(1, warmup) {
            let frame = driver.frame(dt: dt, aspect: aspect)
            guard let buffer = queue.makeCommandBuffer() else { return (nil, 0) }
            beginInstances(for: frame, buffer: buffer)
            encode(frame, pass: pass, size: size, buffer: buffer, driver: driver)
            let gpu: Double = await withCheckedContinuation { continuation in
                buffer.addCompletedHandler { done in continuation.resume(returning: (done.gpuEndTime - done.gpuStartTime) * 1000) }
                buffer.commit()
            }
            total += gpu
        }
        let bytesPerRow = width * 4
        var pixels = [UInt8](repeating: 0, count: bytesPerRow * height)
        resolve.getBytes(&pixels, bytesPerRow: bytesPerRow, from: MTLRegionMake2D(0, 0, width, height), mipmapLevel: 0)
        guard let space = CGColorSpace(name: CGColorSpace.sRGB) else { return (nil, 0) }
        let info = CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)
        let image = pixels.withUnsafeMutableBytes { raw -> CGImage? in
            CGContext(data: raw.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: bytesPerRow, space: space, bitmapInfo: info.rawValue)?.makeImage()
        }
        return (image, total / Double(max(1, warmup)))
    }

    private func drawCubes(_ cubes: [CubeInstance], encoder: MTLRenderCommandEncoder, pipeline: MTLRenderPipelineState?, depth: MTLDepthStencilState?) {
        guard !cubes.isEmpty, let pipeline else { return }
        encoder.setRenderPipelineState(pipeline)
        encoder.setDepthStencilState(depth)
        let length = cubes.count * MemoryLayout<CubeInstance>.stride
        if length <= 4096 {
            cubes.withUnsafeBytes { raw in
                if let base = raw.baseAddress { encoder.setVertexBytes(base, length: length, index: 0) }
            }
        } else {
            guard let buffer = instanceBuffers[instanceSlot], instanceOffset + length <= buffer.length else { return }
            cubes.withUnsafeBytes { raw in
                if let base = raw.baseAddress { buffer.contents().advanced(by: instanceOffset).copyMemory(from: base, byteCount: length) }
            }
            encoder.setVertexBuffer(buffer, offset: instanceOffset, index: 0)
            instanceOffset += Self.aligned(length)
        }
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 36, instanceCount: cubes.count)
    }

    private func countFPS(_ now: CFTimeInterval) {
        fpsFrames += 1
        if fpsTime == 0 { fpsTime = now }
        if now - fpsTime >= 0.5 {
            onFPS?(Int((Double(fpsFrames) / (now - fpsTime)).rounded()))
            fpsFrames = 0
            fpsTime = now
        }
    }

    // MARK: - Frustum culling

    static func frustumPlanes(_ m: Mat4) -> [Vec4] {
        let r0 = Vec4(m.columns.0.x, m.columns.1.x, m.columns.2.x, m.columns.3.x)
        let r1 = Vec4(m.columns.0.y, m.columns.1.y, m.columns.2.y, m.columns.3.y)
        let r2 = Vec4(m.columns.0.z, m.columns.1.z, m.columns.2.z, m.columns.3.z)
        let r3 = Vec4(m.columns.0.w, m.columns.1.w, m.columns.2.w, m.columns.3.w)
        return [r3 + r0, r3 - r0, r3 + r1, r3 - r1, r2, r3 - r2]
    }

    static func boxVisible(_ lo: Vec3, _ hi: Vec3, _ planes: [Vec4]) -> Bool {
        for p in planes {
            let v = Vec3(p.x >= 0 ? hi.x : lo.x, p.y >= 0 ? hi.y : lo.y, p.z >= 0 ? hi.z : lo.z)
            if p.x * v.x + p.y * v.y + p.z * v.z + p.w < 0 { return false }
        }
        return true
    }
}
