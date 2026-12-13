//
//  AudioEngine.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import AVFoundation
import QuartzCore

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
    private var musicBuffers: [MusicTrack: AVAudioPCMBuffer] = [:]
    private var wantedTrack: MusicTrack = .menu
    private var playingTrack: MusicTrack?
    private let format = AVAudioFormat(standardFormatWithSampleRate: SoundSynth.sampleRate, channels: 1)
    private var started = false
    private var wantsMusic = false
    private(set) var isReady = false
    /// When each sound last started, so one shotgun blast does not start the same impact nine times.
    private var lastStart: [SoundID: CFTimeInterval] = [:]
    /// Starting and stopping player nodes waits for the audio thread: it runs here, never on the frame.
    private let voices = VoiceQueue()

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
            #if os(iOS)
            // 28 voices of the high quality HRTF are heavy for a phone's audio thread; the lighter one sounds alike on its speakers.
            node.renderingAlgorithm = .HRTF
            #else
            node.renderingAlgorithm = .HRTFHQ
            #endif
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
        observeInterruptions()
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
            for track in MusicTrack.allCases {
                let music = await Task.detached(priority: .utility) { track.render() }.value
                musicBuffers[track] = makeBuffer(music)
                if wantsMusic && wantedTrack == track { startMusic(track) }
            }
        }
    }

    /// A call, Siri, other headphones or a new output device stop the engine; without this the game stayed silent until relaunched.
    private func observeInterruptions() {
        let center = NotificationCenter.default
        center.addObserver(forName: .AVAudioEngineConfigurationChange, object: engine, queue: .main) { _ in
            MainActor.assumeIsolated { AudioEngine.shared.resume() }
        }
        #if os(iOS)
        center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { note in
            let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            guard raw.flatMap(AVAudioSession.InterruptionType.init(rawValue:)) == .ended else { return }
            MainActor.assumeIsolated { AudioEngine.shared.resume() }
        }
        center.addObserver(forName: AVAudioSession.mediaServicesWereResetNotification, object: nil, queue: .main) { _ in
            MainActor.assumeIsolated { AudioEngine.shared.resume() }
        }
        #endif
    }

    /// Starts the engine again if something stopped it, with the music and the map's ambience where they were.
    func resume() {
        guard started, !engine.isRunning else { return }
        #if os(iOS)
        try? AVAudioSession.sharedInstance().setActive(true)
        #endif
        engine.prepare()
        guard (try? engine.start()) != nil else { return }
        let track = playingTrack
        playingTrack = nil
        if wantsMusic { startMusic(track ?? wantedTrack) }
        if let kind = ambienceKind, let buffer = ambienceBuffers[kind] { playAmbience(buffer) }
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
        musicPlayer.volume = Float(s.masterVolume * s.musicVolume) * (playingTrack ?? wantedTrack).level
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
        let now = CACurrentMediaTime()
        if let last = lastStart[id], now - last < 0.02 { return }
        lastStart[id] = now
        let node: AVAudioPlayerNode
        if position != nil {
            node = spatialPool[nextSpatial]
            nextSpatial = (nextSpatial + 1) % spatialPool.count
        } else {
            node = flatPool[nextFlat]
            nextFlat = (nextFlat + 1) % flatPool.count
        }
        let point = position.map { AVAudio3DPoint(x: $0.x, y: $0.y, z: $0.z) }
        voices.start(Voice(node: node, buffer: buffer, volume: volume * AppSettings.shared.volume(for: id.mix), position: point))
    }

    func updateListener(position: Vec3, forward: Vec3) {
        environment.listenerPosition = AVAudio3DPoint(x: position.x, y: position.y, z: position.z)
        environment.listenerVectorOrientation = AVAudio3DVectorOrientation(
            forward: AVAudio3DVector(x: forward.x, y: forward.y, z: forward.z),
            up: AVAudio3DVector(x: 0, y: 1, z: 0))
    }

    /// Plays a track in a loop; switching tracks starts the new one from the top.
    func startMusic(_ track: MusicTrack = .menu) {
        wantsMusic = true
        wantedTrack = track
        guard playingTrack != track, let buffer = musicBuffers[track], engine.isRunning else { return }
        if playingTrack != nil { musicPlayer.stop() }
        musicPlayer.scheduleBuffer(buffer, at: nil, options: .loops)
        playingTrack = track
        applyVolumes()
        musicPlayer.startPlaying()
    }

    func stopMusic() {
        wantsMusic = false
        guard playingTrack != nil else { return }
        musicPlayer.stop()
        playingTrack = nil
    }

    /// Stops every effect still sounding (leaving a match).
    func stopEffects() {
        voices.stop(spatialPool + flatPool)
    }
}

/// One sound to start on a player node of the pool.
private struct Voice: @unchecked Sendable {
    let node: AVAudioPlayerNode
    let buffer: AVAudioPCMBuffer
    let volume: Float
    let position: AVAudio3DPoint?
}

/// A serial queue for the player node calls that block. Each node is only touched from here once
/// the engine runs, so the calls on one node keep their order.
nonisolated private final class VoiceQueue: @unchecked Sendable {
    private let queue = DispatchQueue(label: "dev.ividi.squarewar.voices", qos: .userInteractive)

    func start(_ voice: Voice) {
        queue.async {
            let node = voice.node
            node.stop()
            if let position = voice.position { node.position = position }
            node.volume = voice.volume
            node.scheduleBuffer(voice.buffer, at: nil, options: .interrupts)
            node.startPlaying()
        }
    }

    func stop(_ nodes: [AVAudioPlayerNode]) {
        let all = UncheckedNodes(nodes: nodes)
        queue.async { for node in all.nodes { node.stop() } }
    }
}

private struct UncheckedNodes: @unchecked Sendable {
    let nodes: [AVAudioPlayerNode]
}

/// The music loops, all synthesised at launch.
enum MusicTrack: CaseIterable, Sendable {
    case menu, match, campaign

    nonisolated func render() -> [Float] {
        switch self {
        case .menu: SoundSynth.menuMusic()
        case .match: SoundSynth.matchMusic()
        case .campaign: SoundSynth.campaignMusic()
        }
    }

    /// How loud the track sits under the music volume: quieter in play, so footsteps stay clear.
    var level: Float {
        switch self {
        case .menu: 0.55
        case .match: 0.28
        case .campaign: 0.36
        }
    }
}
