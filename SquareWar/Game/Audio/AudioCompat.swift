//
//  AudioCompat.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import AVFoundation

/// The throwing AVAudio APIs exist from OS 27; earlier systems keep the original calls.
nonisolated private protocol LegacyEngineConnect {
    func connect(_ node1: AVAudioNode, to node2: AVAudioNode, format: AVAudioFormat?)
}

nonisolated private protocol LegacyPlayerPlay {
    func play()
}

extension AVAudioEngine: LegacyEngineConnect {}
extension AVAudioPlayerNode: LegacyPlayerPlay {}

extension AVAudioEngine {
    func link(_ source: AVAudioNode, to destination: AVAudioNode, format: AVAudioFormat?) {
        if #available(macOS 27.0, iOS 27.0, *) {
            try? connectNode(source, to: destination, format: format)
        } else {
            (self as LegacyEngineConnect).connect(source, to: destination, format: format)
        }
    }
}

extension AVAudioPlayerNode {
    nonisolated func startPlaying() {
        if #available(macOS 27.0, iOS 27.0, *) {
            try? playAudio()
        } else {
            (self as LegacyPlayerPlay).play()
        }
    }
}
