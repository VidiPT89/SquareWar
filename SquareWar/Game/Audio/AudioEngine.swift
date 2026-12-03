//
//  AudioEngine.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import AVFoundation

/// Plays the synthesised sounds: positional 3D effects, interface sounds and the menu music.
final class AudioEngine {
    static let shared = AudioEngine()

    private let engine = AVAudioEngine()
    private let environment = AVAudioEnvironmentNode()
    private let effectsMixer = AVAudioMixerNode()
    private let musicPlayer = AVAudioPlayerNode()
    private let ambiencePlayer = AVAudioPlayerNode()
    private var ambienceBuffers: [AmbienceKind: AVAudioPCMBuffer] = [:]
    private var ambienceKind: AmbienceKind?
    /// 1 outdoors, lower under a roof for outdoor ambiences.
    private var ambienceShade: Float = 1
    private var spatialPool: [AVAudioPlayerNode] = []
    private var flatPool: [AVAudioPlayerNode] = []
    private var nextSpatial = 0
    private var nextFlat = 0
    private var buffers: [SoundID: [AVAudioPCMBuffer]] = [:]
    private var musicBuffer: AVAudioPCMBuffer?
    private let format = AVAudioFormat(standardFormatWithSampleRate: SoundSynth.sampleRate, channels: 1)
    private var started = false
    private var wantsMusic = false
    private var musicPlaying = false
    private(set) var isReady = false

    private init() {}

    /// Builds the graph and synthesises every sound on a background thread.
    func start() {
        guard !started, let format else { return }
        started = true
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif
        engine.attach(environment)
        engine.attach(effectsMixer)
        engine.attach(musicPlayer)
        engine.attach(ambiencePlayer)
        engine.link(environment, to: effectsMixer, format: nil)
        engine.link(effectsMixer, to: engine.mainMixerNode, format: nil)
        engine.link(musicPlayer, to: engine.mainMixerNode, format: format)
        engine.link(ambiencePlayer, to: effectsMixer, format: format)
        environment.distanceAttenuationParameters.distanceAttenuationModel = .inverse
        environment.distanceAttenuationParameters.referenceDistance = 3
        environment.distanceAttenuationParameters.maximumDistance = 90
        environment.distanceAttenuationParameters.rolloffFactor = 1.1
        environment.reverbParameters.enable = true
        environment.reverbParameters.loadFactoryReverbPreset(.mediumHall)
        environment.reverbParameters.level = -12
        environment.renderingAlgorithm = .auto
        for _ in 0..<28 {
            let node = AVAudioPlayerNode()
            engine.attach(node)
            engine.link(node, to: environment, format: format)
            node.renderingAlgorithm = .HRTFHQ
            node.reverbBlend = 0.25
            spatialPool.append(node)
        }
        for _ in 0..<14 {
            let node = AVAudioPlayerNode()
            engine.attach(node)
            engine.link(node, to: effectsMixer, format: format)
            flatPool.append(node)
        }
        applyVolumes()
        engine.prepare()
        try? engine.start()
        Task {
            let rendered = await Task.detached(priority: .userInitiated) { () -> [SoundID: [[Float]]] in
                var out: [SoundID: [[Float]]] = [:]
                for id in SoundID.allCases {
                    out[id] = (0..<id.variants).map { SoundSynth.render(id, variant: $0) }
                }
                return out
            }.value
            for (id, variants) in rendered { buffers[id] = variants.compactMap(makeBuffer) }
            isReady = true
            let music = await Task.detached(priority: .utility) { SoundSynth.menuMusic() }.value
            musicBuffer = makeBuffer(music)
            if wantsMusic { startMusic() }
        }
    }

    private func makeBuffer(_ samples: [Float]) -> AVAudioPCMBuffer? {
        guard let format, let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(samples.count)),
              let channel = buffer.floatChannelData?[0] else { return nil }
        buffer.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { src in
            if let base = src.baseAddress { channel.update(from: base, count: samples.count) }
        }
        return buffer
    }

    func applyVolumes() {
        let s = AppSettings.shared
        effectsMixer.outputVolume = Float(s.masterVolume * s.effectsVolume)
        musicPlayer.volume = Float(s.masterVolume * s.musicVolume) * 0.55
        ambiencePlayer.volume = Float(s.worldVolume) * 0.5 * ambienceShade
    }

    /// Loops the map's background sound, synthesising it the first time.
    func startAmbience(_ kind: AmbienceKind) {
        ambienceKind = kind
        ambienceShade = 1
        applyVolumes()
        if let buffer = ambienceBuffers[kind] {
            playAmbience(buffer)
            return
        }
        Task {
            let samples = await Task.detached(priority: .utility) { SoundSynth.ambience(kind) }.value
            guard let buffer = makeBuffer(samples) else { return }
            ambienceBuffers[kind] = buffer
            if ambienceKind == kind { playAmbience(buffer) }
        }
    }

    private func playAmbience(_ buffer: AVAudioPCMBuffer) {
        guard engine.isRunning else { return }
        ambiencePlayer.stop()
        ambiencePlayer.scheduleBuffer(buffer, at: nil, options: .loops)
        ambiencePlayer.startPlaying()
    }

    func stopAmbience() {
        ambienceKind = nil
        ambiencePlayer.stop()
    }

    /// Indoors the reverb grows and the wind or the sea outside quietens.
    func setIndoors(_ indoors: Bool) {
        environment.reverbParameters.level = indoors ? -4 : -12
        let shade: Float = indoors && (ambienceKind?.outdoor ?? false) ? 0.35 : 1
        guard shade != ambienceShade else { return }
        ambienceShade = shade
        applyVolumes()
    }

    /// Plays a sound. With a position it is heard in 3D from there, otherwise it plays in the centre.
    func play(_ id: SoundID, at position: Vec3? = nil, volume: Float = 1) {
        guard isReady, engine.isRunning, let variants = buffers[id], let buffer = variants.randomElement() else { return }
        let node: AVAudioPlayerNode
        if let position {
            node = spatialPool[nextSpatial]
            nextSpatial = (nextSpatial + 1) % spatialPool.count
            node.position = AVAudio3DPoint(x: position.x, y: position.y, z: position.z)
        } else {
            node = flatPool[nextFlat]
            nextFlat = (nextFlat + 1) % flatPool.count
        }
        node.stop()
        node.volume = volume * AppSettings.shared.volume(for: id.mix)
        node.scheduleBuffer(buffer, at: nil, options: .interrupts)
        node.startPlaying()
    }

    func updateListener(position: Vec3, forward: Vec3) {
        environment.listenerPosition = AVAudio3DPoint(x: position.x, y: position.y, z: position.z)
        environment.listenerVectorOrientation = AVAudio3DVectorOrientation(
            forward: AVAudio3DVector(x: forward.x, y: forward.y, z: forward.z),
            up: AVAudio3DVector(x: 0, y: 1, z: 0))
    }

    func startMusic() {
        wantsMusic = true
        guard let musicBuffer, engine.isRunning, !musicPlaying else { return }
        musicPlayer.scheduleBuffer(musicBuffer, at: nil, options: .loops)
        musicPlayer.startPlaying()
        musicPlaying = true
    }

    func stopMusic() {
        wantsMusic = false
        guard musicPlaying else { return }
        musicPlayer.stop()
        musicPlaying = false
    }

    /// Stops every effect still sounding (leaving a match).
    func stopEffects() {
        for node in spatialPool + flatPool { node.stop() }
    }
}
