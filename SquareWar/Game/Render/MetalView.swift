//
//  MetalView.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import SwiftUI
import MetalKit

/// Hosts an `MTKView` in SwiftUI and keeps its renderer alive.
final class MetalCoordinator {
    let renderer: Renderer?

    init() {
        renderer = Renderer(device: MTLCreateSystemDefaultDevice())
    }
}

#if os(macOS)
/// MTKView that reports clicks, so a click can capture the mouse for aiming.
final class GameMTKView: MTKView {
    var onMouseDown: (() -> Void)?
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
    override func mouseDown(with event: NSEvent) { onMouseDown?() }
}

struct MetalView: NSViewRepresentable {
    let driver: FrameDriver
    var preferredFPS = 60
    var renderScale = 1.0
    var onMouseDown: (() -> Void)?
    var onFPS: ((Int) -> Void)?
    /// Called once when Metal could not be set up, so the screen can explain instead of staying black.
    var onUnavailable: (() -> Void)?

    func makeCoordinator() -> MetalCoordinator { MetalCoordinator() }

    func makeNSView(context: Context) -> GameMTKView {
        let view = GameMTKView(frame: .zero, device: context.coordinator.renderer?.device)
        if context.coordinator.renderer == nil, let onUnavailable { DispatchQueue.main.async { onUnavailable() } }
        configure(view, context: context)
        return view
    }

    func updateNSView(_ view: GameMTKView, context: Context) {
        view.preferredFramesPerSecond = preferredFPS
        context.coordinator.renderer?.driver = driver
        context.coordinator.renderer?.onFPS = onFPS
        view.onMouseDown = onMouseDown
    }

    private func configure(_ view: GameMTKView, context: Context) {
        view.colorPixelFormat = Renderer.colorFormat
        view.depthStencilPixelFormat = Renderer.depthFormat
        view.sampleCount = Renderer.sampleCount
        view.preferredFramesPerSecond = preferredFPS
        view.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        view.delegate = context.coordinator.renderer
        view.onMouseDown = onMouseDown
        context.coordinator.renderer?.driver = driver
        context.coordinator.renderer?.onFPS = onFPS
    }
}
#else
struct MetalView: UIViewRepresentable {
    let driver: FrameDriver
    var preferredFPS = 60
    var renderScale = 1.0
    var onMouseDown: (() -> Void)?
    var onFPS: ((Int) -> Void)?
    /// Called once when Metal could not be set up, so the screen can explain instead of staying black.
    var onUnavailable: (() -> Void)?

    func makeCoordinator() -> MetalCoordinator { MetalCoordinator() }

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: context.coordinator.renderer?.device)
        if context.coordinator.renderer == nil, let onUnavailable { DispatchQueue.main.async { onUnavailable() } }
        view.colorPixelFormat = Renderer.colorFormat
        view.depthStencilPixelFormat = Renderer.depthFormat
        view.sampleCount = Renderer.sampleCount
        view.preferredFramesPerSecond = preferredFPS
        view.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        view.delegate = context.coordinator.renderer
        view.isMultipleTouchEnabled = true
        view.isUserInteractionEnabled = false
        context.coordinator.renderer?.driver = driver
        context.coordinator.renderer?.onFPS = onFPS
        return view
    }

    func updateUIView(_ view: MTKView, context: Context) {
        view.preferredFramesPerSecond = preferredFPS
        // Rendering below the screen's density is what the battery saver trades for frames.
        let display = view.window?.screen.scale ?? view.traitCollection.displayScale
        let scale = max(1, display) * renderScale
        if abs(view.contentScaleFactor - scale) > 0.01 { view.contentScaleFactor = scale }
        context.coordinator.renderer?.driver = driver
        context.coordinator.renderer?.onFPS = onFPS
    }
}
#endif
