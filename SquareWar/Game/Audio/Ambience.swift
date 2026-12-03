//
//  Ambience.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation

/// The background sound of a map, synthesised like every other sound of the game.
nonisolated enum AmbienceKind: Sendable {
    /// Gusts of warm wind over open sand.
    case wind
    /// Thin cold wind with a whistle now and then.
    case coldWind
    /// Waves against the quay and far gulls.
    case harbor
    /// Insects and birds under the trees.
    case jungle
    /// Air vents and the hum of lights indoors.
    case interior

    /// Outdoor ambiences fade when the listener walks under a roof.
    var outdoor: Bool { self != .interior }
}

nonisolated extension MapID {
    var ambience: AmbienceKind {
        switch self {
        case .sandstoneCitadel, .pixelArena: .wind
        case .frostbyteStation: .coldWind
        case .harbor17: .harbor
        case .jungleRuins, .millbrookVillage: .jungle
        case .metroLine: .interior
        case .reactorPlant: .wind
        case .skylineRooftops: .coldWind
        case .blocktownOffice, .aimRange: .interior
        }
    }
}

nonisolated extension SoundSynth {
    /// A seamless 16 second loop: one more second is rendered and folded back over the start.
    static func ambience(_ kind: AmbienceKind) -> [Float] {
        let loop = Int(16 * sampleRate)
        let fade = Int(sampleRate)
        let raw = renderAmbience(kind, samples: loop + fade)
        var out = Array(raw[0..<loop])
        for i in 0..<fade {
            let t = Float(i) / Float(fade)
            out[i] = out[i] * t + raw[loop + i] * (1 - t)
        }
        return out
    }

    private static func renderAmbience(_ kind: AmbienceKind, samples n: Int) -> [Float] {
        var noise = Noise(seed: 9001)
        var low = OnePole(cutoff: 380)
        var mid = OnePole(cutoff: 900)
        var high = OnePole(cutoff: 5200)
        var s = [Float](repeating: 0, count: n)
        let rate = Float(sampleRate)
        // Short calls (gulls, birds, whistles) at fixed times so the loop is the same every run.
        var calls: [(start: Int, length: Int, f0: Float, f1: Float, volume: Float)] = []
        var rng = SeededRandom(seed: 77)
        switch kind {
        case .harbor:
            for _ in 0..<5 { calls.append((Int(rng.unit() * Float(n - Int(rate))), Int(rate * 0.35), 2100, 1500, 0.05)) }
        case .jungle:
            for _ in 0..<14 {
                let f = 2600 + rng.unit() * 1800
                calls.append((Int(rng.unit() * Float(n - Int(rate))), Int(rate * (0.08 + rng.unit() * 0.12)), f, f * 1.25, 0.04))
            }
        case .coldWind:
            for _ in 0..<3 { calls.append((Int(rng.unit() * Float(n - Int(rate * 3))), Int(rate * 2.2), 700, 950, 0.025)) }
        default:
            break
        }
        for i in 0..<n {
            let t = Float(i) / rate
            let r = noise.next()
            var v: Float
            switch kind {
            case .wind:
                let gust = 0.55 + 0.45 * sin(t * 0.7) * sin(t * 0.23 + 1)
                v = low.lowpass(r) * 2.2 * gust + mid.lowpass(r) * 0.25 * gust * gust
            case .coldWind:
                let gust = 0.5 + 0.5 * sin(t * 1.1) * sin(t * 0.31)
                v = mid.lowpass(r) * 1.1 * gust + high.highpass(r) * 0.02
            case .harbor:
                let swell = pow(max(0, sin(t * 2 * .pi / 5.3)), 3)
                v = low.lowpass(r) * (0.5 + 2.4 * swell) + mid.lowpass(r) * 0.4 * swell
            case .jungle:
                let buzz = 0.5 + 0.5 * sin(t * 2 * .pi * 18) * (0.6 + 0.4 * sin(t * 0.9))
                v = high.highpass(r) * 0.05 * buzz + low.lowpass(r) * 0.6
            case .interior:
                v = sin(2 * .pi * 50 * t) * 0.03 + sin(2 * .pi * 100 * t) * 0.015 + mid.lowpass(r) * 0.35
            }
            s[i] = v
        }
        for call in calls {
            for k in 0..<call.length where call.start + k < n {
                let p = Float(k) / Float(call.length)
                let f = call.f0 + (call.f1 - call.f0) * p
                let env = sin(p * .pi) * (kind == .jungle ? 1 : (0.6 + 0.4 * sin(p * 40)))
                s[call.start + k] += sin(2 * .pi * f * Float(k) / rate) * env * call.volume
            }
        }
        let peak = s.map(abs).max() ?? 1
        let gain: Float = 0.35 / max(peak, 0.001)
        for i in 0..<n { s[i] *= gain }
        return s
    }
}
