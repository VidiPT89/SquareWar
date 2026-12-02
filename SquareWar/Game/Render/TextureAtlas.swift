//
//  TextureAtlas.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Metal

/// Uploads every procedural texture into one 2D texture array with mipmaps.
enum TextureAtlas {
    static func make(device: MTLDevice, queue: MTLCommandQueue) -> MTLTexture? {
        let size = Texture.size
        let descriptor = MTLTextureDescriptor()
        descriptor.textureType = .type2DArray
        descriptor.pixelFormat = .rgba8Unorm_srgb
        descriptor.width = size
        descriptor.height = size
        descriptor.arrayLength = Texture.allCases.count
        descriptor.mipmapLevelCount = 5
        descriptor.usage = .shaderRead
        guard let texture = device.makeTexture(descriptor: descriptor) else { return nil }
        for t in Texture.allCases {
            let pixels = TextureGenerator.pixels(for: t)
            pixels.withUnsafeBytes { raw in
                guard let base = raw.baseAddress else { return }
                texture.replace(region: MTLRegionMake2D(0, 0, size, size), mipmapLevel: 0, slice: Int(t.rawValue),
                                withBytes: base, bytesPerRow: size * 4, bytesPerImage: size * size * 4)
            }
        }
        if let buffer = queue.makeCommandBuffer(), let blit = buffer.makeBlitCommandEncoder() {
            blit.generateMipmaps(for: texture)
            blit.endEncoding()
            buffer.commit()
        }
        return texture
    }

    static func makeSampler(device: MTLDevice) -> MTLSamplerState? {
        let d = MTLSamplerDescriptor()
        d.magFilter = .nearest
        d.minFilter = .linear
        d.mipFilter = .linear
        d.maxAnisotropy = 8
        d.sAddressMode = .repeat
        d.tAddressMode = .repeat
        return device.makeSamplerState(descriptor: d)
    }
}
