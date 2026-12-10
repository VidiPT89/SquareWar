//
//  SoundSynth.swift
//  Square War
//
//  Created by David Arsénio Martins.
//

import Foundation

/// Groups of sounds with their own volume in Settings.
nonisolated enum SoundMix: Sendable {
    case interface, weapons, footsteps, world
}

nonisolated enum SoundID: String, CaseIterable, Sendable {
    // Interface
    case uiClick, uiHover, uiBack, buy, deny, splashBlock, splashBoom
    // Weapons
    case pistol, pistolHeavy, smg, rifle, rifleHeavy, shotgun, sniper, sniperHeavy, lmg, silenced
    case knifeSwing, knifeHit, dryFire, magOut, magIn, slide, bolt, draw, zoom
    // Player and world
    case footStone, footSand, footWood, footMetal, jump, land, hurt
    case hitFlesh, headshot, hitMarker, killConfirm
    case impactStone, impactWood, impactMetal, glassBreak, crateBreak
    case explosion, flashPop, earRing, smokeHiss, grenadeBounce, pinPull, fireIgnite, fireCrackle
    case targetHit, targetSpawn, countdown, sessionEnd, streak, heartbeat
    // Rounds
    case bombBeep, bombPlanted, bombDefused, plantStart, roundStart, roundWin, roundLose, radio, moneyEarned

    var mix: SoundMix {
        switch self {
        case .uiClick, .uiHover, .uiBack, .buy, .deny, .splashBlock, .splashBoom, .moneyEarned, .countdown, .sessionEnd,
             .roundStart, .roundWin, .roundLose, .radio, .hitMarker, .killConfirm, .targetSpawn, .streak, .heartbeat:
            .interface
        case .pistol, .pistolHeavy, .smg, .rifle, .rifleHeavy, .shotgun, .sniper, .sniperHeavy, .lmg, .silenced,
             .knifeSwing, .knifeHit, .dryFire, .magOut, .magIn, .slide, .bolt, .draw, .zoom:
            .weapons
        case .footStone, .footSand, .footWood, .footMetal, .jump, .land:
            .footsteps
        default:
            .world
        }
    }

    /// Variants rendered with small random differences, so repeated sounds do not feel mechanical.
    var variants: Int {
        switch self {
        case .pistol, .pistolHeavy, .smg, .rifle, .rifleHeavy, .shotgun, .lmg, .silenced: 3
        case .footStone, .footSand, .footWood, .footMetal: 4
        case .impactStone, .impactWood, .impactMetal, .hitFlesh: 3
        default: 1
        }
    }
}

/// Synthesises every sound effect and the menu music from oscillators and filtered noise.
nonisolated enum SoundSynth {
    static let sampleRate: Double = 44_100

    struct Noise {
        var rng: SeededRandom
        init(seed: UInt64) { rng = SeededRandom(seed: seed) }
        mutating func next() -> Float { rng.unit() * 2 - 1 }
    }

    struct OnePole {
        var a: Float
        var z: Float = 0
        init(cutoff: Float) {
            a = exp(-2 * .pi * cutoff / Float(SoundSynth.sampleRate))
        }
        mutating func lowpass(_ x: Float) -> Float { z = x * (1 - a) + z * a; return z }
        mutating func highpass(_ x: Float) -> Float { x - lowpass(x) }
    }

    static func render(_ id: SoundID, variant: Int) -> [Float] {
        let stable = id.rawValue.unicodeScalars.reduce(UInt64(5381)) { $0 &* 33 &+ UInt64($1.value) }
        let seed = stable &* 31 &+ UInt64(variant) &* 7919 &+ 17
        let jitter = 1 + (Float(variant) - 1) * 0.05
        switch id {
        case .uiClick: return tone(0.05, freq: 1250, decay: 70, harmonics: [1, 0.35], volume: 0.35)
        case .uiHover: return tone(0.035, freq: 880, decay: 90, harmonics: [1], volume: 0.16)
        case .uiBack: return sweep(0.08, from: 900, to: 500, decay: 40, volume: 0.3)
        case .buy: return concat([tone(0.07, freq: 988, decay: 40, harmonics: [1, 0.3], volume: 0.3),
                                  tone(0.14, freq: 1480, decay: 25, harmonics: [1, 0.3], volume: 0.3)])
        case .deny: return concat([tone(0.08, freq: 220, decay: 20, harmonics: [1, 0.5, 0.3], volume: 0.35),
                                   tone(0.12, freq: 180, decay: 20, harmonics: [1, 0.5, 0.3], volume: 0.35)])
        case .splashBlock: return thud(0.14, freq: 140, noiseAmount: 0.4, seed: seed, volume: 0.45)
        case .splashBoom: return explosion(1.4, seed: seed, volume: 0.55, brightness: 0.6)
        case .pistol: return gunshot(0.32, crack: 0.7, cutoff: 3200 * jitter, body: 150, decay: 26, boom: 0.35, seed: seed)
        case .pistolHeavy: return gunshot(0.5, crack: 0.9, cutoff: 2600 * jitter, body: 95, decay: 16, boom: 0.7, seed: seed)
        case .smg: return gunshot(0.26, crack: 0.6, cutoff: 3600 * jitter, body: 170, decay: 32, boom: 0.3, seed: seed)
        case .rifle: return gunshot(0.42, crack: 0.85, cutoff: 3000 * jitter, body: 110, decay: 20, boom: 0.55, seed: seed)
        case .rifleHeavy: return gunshot(0.5, crack: 1, cutoff: 2500 * jitter, body: 90, decay: 17, boom: 0.7, seed: seed)
        case .shotgun: return gunshot(0.6, crack: 1, cutoff: 2000 * jitter, body: 80, decay: 12, boom: 0.9, seed: seed)
        case .sniper: return gunshot(0.8, crack: 1, cutoff: 2800, body: 85, decay: 10, boom: 0.8, seed: seed)
        case .sniperHeavy: return gunshot(1.1, crack: 1, cutoff: 2200, body: 60, decay: 7, boom: 1, seed: seed)
        case .lmg: return gunshot(0.4, crack: 0.9, cutoff: 2700 * jitter, body: 95, decay: 20, boom: 0.65, seed: seed)
        case .silenced: return silenced(seed: seed, jitter: jitter)
        case .knifeSwing: return swish(0.22, seed: seed, volume: 0.35)
        case .knifeHit: return mix(thud(0.12, freq: 160, noiseAmount: 0.6, seed: seed, volume: 0.5), swish(0.1, seed: seed &+ 3, volume: 0.25))
        case .dryFire: return click(0.03, freq: 3200, seed: seed, volume: 0.3)
        case .magOut: return concat([click(0.04, freq: 2400, seed: seed, volume: 0.35), silence(0.03), click(0.05, freq: 1500, seed: seed &+ 1, volume: 0.25)])
        case .magIn: return concat([click(0.03, freq: 1800, seed: seed, volume: 0.3), silence(0.04), click(0.06, freq: 2800, seed: seed &+ 2, volume: 0.45)])
        case .slide: return concat([click(0.05, freq: 2100, seed: seed, volume: 0.4), silence(0.06), click(0.06, freq: 3000, seed: seed &+ 5, volume: 0.45)])
        case .bolt: return concat([click(0.06, freq: 1700, seed: seed, volume: 0.4), silence(0.09), click(0.07, freq: 2600, seed: seed &+ 5, volume: 0.45)])
        case .draw: return mix(swish(0.18, seed: seed, volume: 0.18), concat([silence(0.1), click(0.04, freq: 2600, seed: seed, volume: 0.25)]))
        case .zoom: return click(0.05, freq: 900, seed: seed, volume: 0.3)
        case .footStone: return footstep(seed: seed, cutoff: 1800 * jitter, body: 110, ring: 0, volume: 0.32)
        case .footSand: return footstep(seed: seed, cutoff: 3800 * jitter, body: 0, ring: 0, volume: 0.2, length: 0.16)
        case .footWood: return footstep(seed: seed, cutoff: 900 * jitter, body: 180, ring: 0, volume: 0.36)
        case .footMetal: return footstep(seed: seed, cutoff: 2600 * jitter, body: 0, ring: 1150 * jitter, volume: 0.3)
        case .jump: return thud(0.1, freq: 90, noiseAmount: 0.5, seed: seed, volume: 0.25)
        case .land: return thud(0.16, freq: 70, noiseAmount: 0.6, seed: seed, volume: 0.45)
        case .hurt: return thud(0.22, freq: 60, noiseAmount: 0.3, seed: seed, volume: 0.6)
        case .hitFlesh: return thud(0.09, freq: 130 * jitter, noiseAmount: 0.8, seed: seed, volume: 0.5)
        case .headshot: return mix(tone(0.32, freq: 2350, decay: 14, harmonics: [1, 0.5, 0.25], volume: 0.4), thud(0.1, freq: 140, noiseAmount: 0.7, seed: seed, volume: 0.45))
        case .hitMarker: return click(0.035, freq: 3600, seed: seed, volume: 0.3)
        case .streak: return concat([tone(0.07, freq: 784, decay: 26, harmonics: [1, 0.45, 0.2], volume: 0.3),
                                     tone(0.07, freq: 988, decay: 26, harmonics: [1, 0.45, 0.2], volume: 0.3),
                                     tone(0.26, freq: 1319, decay: 9, harmonics: [1, 0.5, 0.25], volume: 0.34)])
        case .heartbeat: return concat([thud(0.11, freq: 58, noiseAmount: 0.12, seed: seed, volume: 0.6), silence(0.07),
                                        thud(0.15, freq: 50, noiseAmount: 0.08, seed: seed &+ 1, volume: 0.45)])
        case .killConfirm: return concat([tone(0.06, freq: 1320, decay: 30, harmonics: [1, 0.4], volume: 0.3), tone(0.16, freq: 1760, decay: 18, harmonics: [1, 0.4], volume: 0.3)])
        case .impactStone: return impact(seed: seed, cutoff: 3500 * jitter, ring: 0, volume: 0.3)
        case .impactWood: return impact(seed: seed, cutoff: 1400 * jitter, ring: 0, volume: 0.35)
        case .impactMetal: return impact(seed: seed, cutoff: 4500 * jitter, ring: 2200 * jitter, volume: 0.32)
        case .glassBreak: return glass(seed: seed)
        case .crateBreak: return mix(thud(0.3, freq: 110, noiseAmount: 1, seed: seed, volume: 0.6), impact(seed: seed &+ 9, cutoff: 1200, ring: 0, volume: 0.4))
        case .explosion: return explosion(1.9, seed: seed, volume: 1, brightness: 1)
        case .flashPop: return mix(gunshot(0.35, crack: 1, cutoff: 6000, body: 200, decay: 22, boom: 0.3, seed: seed), click(0.05, freq: 4200, seed: seed, volume: 0.5))
        case .earRing: return earRing()
        case .smokeHiss: return hiss(2.2, seed: seed)
        case .fireIgnite: return mix(explosion(0.7, seed: seed, volume: 0.45, brightness: 0.4), hiss(0.9, seed: seed &+ 3))
        case .fireCrackle: return crackle(0.8, seed: seed)
        case .grenadeBounce: return mix(click(0.05, freq: 1600, seed: seed, volume: 0.45), thud(0.06, freq: 200, noiseAmount: 0.3, seed: seed, volume: 0.3))
        case .pinPull: return concat([click(0.03, freq: 2800, seed: seed, volume: 0.35), tone(0.18, freq: 3400, decay: 22, harmonics: [1], volume: 0.15)])
        case .targetHit: return mix(tone(0.25, freq: 1568, decay: 16, harmonics: [1, 0.5, 0.2], volume: 0.35), tone(0.25, freq: 2093, decay: 20, harmonics: [1], volume: 0.2))
        case .targetSpawn: return tone(0.06, freq: 660, decay: 50, harmonics: [1, 0.2], volume: 0.12)
        case .countdown: return tone(0.12, freq: 880, decay: 18, harmonics: [1, 0.3], volume: 0.35)
        case .sessionEnd: return concat([tone(0.1, freq: 784, decay: 18, harmonics: [1, 0.3], volume: 0.35),
                                         tone(0.1, freq: 988, decay: 18, harmonics: [1, 0.3], volume: 0.35),
                                         tone(0.3, freq: 1319, decay: 8, harmonics: [1, 0.3], volume: 0.35)])
        case .bombBeep: return tone(0.09, freq: 2100, decay: 30, harmonics: [1, 0.25], volume: 0.4)
        case .bombPlanted: return concat([tone(0.08, freq: 1800, decay: 25, harmonics: [1], volume: 0.35), silence(0.05),
                                          tone(0.08, freq: 1800, decay: 25, harmonics: [1], volume: 0.35), silence(0.05),
                                          tone(0.25, freq: 2400, decay: 10, harmonics: [1, 0.3], volume: 0.4)])
        case .bombDefused: return concat([sweep(0.25, from: 1600, to: 500, decay: 8, volume: 0.35), click(0.05, freq: 2200, seed: seed, volume: 0.4)])
        case .plantStart: return concat([click(0.04, freq: 2600, seed: seed, volume: 0.35), silence(0.08), click(0.04, freq: 2900, seed: seed &+ 1, volume: 0.35),
                                         silence(0.08), click(0.04, freq: 3200, seed: seed &+ 2, volume: 0.35)])
        case .roundStart: return concat([tone(0.12, freq: 523, decay: 10, harmonics: [1, 0.5, 0.25], volume: 0.3),
                                         tone(0.24, freq: 784, decay: 6, harmonics: [1, 0.5, 0.25], volume: 0.32)])
        case .roundWin: return concat([tone(0.12, freq: 659, decay: 9, harmonics: [1, 0.4, 0.2], volume: 0.32),
                                       tone(0.12, freq: 784, decay: 9, harmonics: [1, 0.4, 0.2], volume: 0.32),
                                       tone(0.45, freq: 1047, decay: 4, harmonics: [1, 0.4, 0.2], volume: 0.34)])
        case .roundLose: return concat([tone(0.16, freq: 494, decay: 8, harmonics: [1, 0.5, 0.3], volume: 0.3),
                                        tone(0.16, freq: 440, decay: 8, harmonics: [1, 0.5, 0.3], volume: 0.3),
                                        tone(0.5, freq: 330, decay: 4, harmonics: [1, 0.5, 0.3], volume: 0.3)])
        case .radio: return concat([hiss(0.06, seed: seed), tone(0.05, freq: 1400, decay: 40, harmonics: [1], volume: 0.18)])
        case .moneyEarned: return concat([tone(0.05, freq: 1568, decay: 40, harmonics: [1], volume: 0.18), tone(0.08, freq: 2093, decay: 30, harmonics: [1], volume: 0.18)])
        }
    }

    // MARK: - Building blocks

    private static func count(_ seconds: Double) -> Int { Int(seconds * sampleRate) }

    private static func silence(_ seconds: Double) -> [Float] { [Float](repeating: 0, count: count(seconds)) }

    private static func concat(_ parts: [[Float]]) -> [Float] { parts.flatMap { $0 } }

    private static func mix(_ a: [Float], _ b: [Float]) -> [Float] {
        var out = [Float](repeating: 0, count: max(a.count, b.count))
        for i in 0..<a.count { out[i] += a[i] }
        for i in 0..<b.count { out[i] += b[i] }
        return out
    }

    private static func finish(_ s: inout [Float], volume: Float) {
        let fade = min(200, s.count)
        for i in 0..<s.count { s[i] = tanh(s[i] * volume * 1.2) }
        for i in 0..<fade { s[s.count - 1 - i] *= Float(i) / Float(fade) }
    }

    private static func tone(_ seconds: Double, freq: Float, decay: Float, harmonics: [Float], volume: Float) -> [Float] {
        let n = count(seconds)
        var s = [Float](repeating: 0, count: n)
        for i in 0..<n {
            let t = Float(i) / Float(sampleRate)
            var v: Float = 0
            for (h, amp) in harmonics.enumerated() { v += sin(2 * .pi * freq * Float(h + 1) * t) * amp }
            let attack = min(1, t * 400)
            s[i] = v * exp(-t * decay) * attack
        }
        finish(&s, volume: volume)
        return s
    }

    private static func sweep(_ seconds: Double, from f0: Float, to f1: Float, decay: Float, volume: Float) -> [Float] {
        let n = count(seconds)
        var s = [Float](repeating: 0, count: n)
        var phase: Float = 0
        for i in 0..<n {
            let t = Float(i) / Float(sampleRate)
            let f = f0 + (f1 - f0) * Float(i) / Float(n)
            phase += 2 * .pi * f / Float(sampleRate)
            s[i] = sin(phase) * exp(-t * decay) * min(1, t * 300)
        }
        finish(&s, volume: volume)
        return s
    }

    private static func click(_ seconds: Double, freq: Float, seed: UInt64, volume: Float) -> [Float] {
        let n = count(seconds)
        var noise = Noise(seed: seed)
        var hp = OnePole(cutoff: 1200)
        var s = [Float](repeating: 0, count: n)
        for i in 0..<n {
            let t = Float(i) / Float(sampleRate)
            let ring = sin(2 * .pi * freq * t) * exp(-t * 90)
            s[i] = hp.highpass(noise.next()) * exp(-t * 260) * 0.8 + ring * 0.6
        }
        finish(&s, volume: volume)
        return s
    }

    private static func thud(_ seconds: Double, freq: Float, noiseAmount: Float, seed: UInt64, volume: Float) -> [Float] {
        let n = count(seconds)
        var noise = Noise(seed: seed)
        var lp = OnePole(cutoff: 900)
        var s = [Float](repeating: 0, count: n)
        var phase: Float = 0
        for i in 0..<n {
            let t = Float(i) / Float(sampleRate)
            let f = freq * (1 + 1.5 * exp(-t * 30))
            phase += 2 * .pi * f / Float(sampleRate)
            s[i] = sin(phase) * exp(-t * 22) + lp.lowpass(noise.next()) * exp(-t * 35) * noiseAmount * 1.5
        }
        finish(&s, volume: volume)
        return s
    }

    private static func swish(_ seconds: Double, seed: UInt64, volume: Float) -> [Float] {
        let n = count(seconds)
        var noise = Noise(seed: seed)
        var s = [Float](repeating: 0, count: n)
        var lp = OnePole(cutoff: 600)
        var hp = OnePole(cutoff: 300)
        for i in 0..<n {
            let p = Float(i) / Float(n)
            lp = OnePole(cutoff: 500 + 3500 * sin(p * .pi))
            lp.z = s[max(0, i - 1)]
            let env = sin(p * .pi)
            s[i] = hp.highpass(lp.lowpass(noise.next())) * env * 1.6
        }
        finish(&s, volume: volume)
        return s
    }

    // swiftlint:disable:next function_parameter_count
    private static func gunshot(_ seconds: Double, crack: Float, cutoff: Float, body: Float, decay: Float, boom: Float, seed: UInt64) -> [Float] {
        let n = count(seconds)
        var noise = Noise(seed: seed)
        var lp = OnePole(cutoff: cutoff)
        var tailLP = OnePole(cutoff: cutoff * 0.25)
        var s = [Float](repeating: 0, count: n)
        var phase: Float = 0
        for i in 0..<n {
            let t = Float(i) / Float(sampleRate)
            let r = noise.next()
            let transient = r * exp(-t * 90) * crack
            let bodyNoise = lp.lowpass(r) * exp(-t * decay) * 2.2
            let f = body * (1 + 2.5 * exp(-t * 40))
            phase += 2 * .pi * f / Float(sampleRate)
            let low = sin(phase) * exp(-t * 14) * boom
            let tail = tailLP.lowpass(r) * exp(-t * decay * 0.3) * 0.9
            s[i] = transient + bodyNoise + low + tail
        }
        // A short slap back, like a wall nearby.
        let delay = count(0.045)
        for i in stride(from: n - 1, through: delay, by: -1) { s[i] += s[i - delay] * 0.22 }
        finish(&s, volume: 0.95)
        return s
    }

    private static func silenced(seed: UInt64, jitter: Float) -> [Float] {
        let n = count(0.22)
        var noise = Noise(seed: seed)
        var lp = OnePole(cutoff: 1100 * jitter)
        var s = [Float](repeating: 0, count: n)
        var phase: Float = 0
        for i in 0..<n {
            let t = Float(i) / Float(sampleRate)
            phase += 2 * .pi * 180 * (1 + exp(-t * 50)) / Float(sampleRate)
            s[i] = lp.lowpass(noise.next()) * exp(-t * 30) * 2 + sin(phase) * exp(-t * 35) * 0.5
        }
        finish(&s, volume: 0.6)
        return s
    }

    // swiftlint:disable:next function_parameter_count
    private static func footstep(seed: UInt64, cutoff: Float, body: Float, ring: Float, volume: Float, length: Double = 0.12) -> [Float] {
        let n = count(length)
        var noise = Noise(seed: seed)
        var lp = OnePole(cutoff: cutoff)
        var s = [Float](repeating: 0, count: n)
        for i in 0..<n {
            let t = Float(i) / Float(sampleRate)
            var v = lp.lowpass(noise.next()) * exp(-t * 45) * 2
            if body > 0 { v += sin(2 * .pi * body * t) * exp(-t * 50) * 0.6 }
            if ring > 0 { v += sin(2 * .pi * ring * t) * exp(-t * 28) * 0.35 + sin(2 * .pi * ring * 1.53 * t) * exp(-t * 34) * 0.2 }
            s[i] = v
        }
        finish(&s, volume: volume)
        return s
    }

    private static func impact(seed: UInt64, cutoff: Float, ring: Float, volume: Float) -> [Float] {
        let n = count(0.14)
        var noise = Noise(seed: seed)
        var lp = OnePole(cutoff: cutoff)
        var s = [Float](repeating: 0, count: n)
        for i in 0..<n {
            let t = Float(i) / Float(sampleRate)
            var v = lp.lowpass(noise.next()) * exp(-t * 60) * 2.2
            if ring > 0 { v += sin(2 * .pi * ring * t) * exp(-t * 30) * 0.4 }
            s[i] = v
        }
        finish(&s, volume: volume)
        return s
    }

    private static func glass(seed: UInt64) -> [Float] {
        let n = count(0.7)
        var rng = SeededRandom(seed: seed)
        var noise = Noise(seed: seed &+ 1)
        var hp = OnePole(cutoff: 2500)
        var s = [Float](repeating: 0, count: n)
        for i in 0..<n {
            let t = Float(i) / Float(sampleRate)
            s[i] = hp.highpass(noise.next()) * exp(-t * 14) * 0.7
        }
        for _ in 0..<26 {
            let start = Int(rng.range(0, 0.45) * Float(sampleRate))
            let f = rng.range(2200, 7000)
            let amp = rng.range(0.15, 0.4)
            for j in 0..<count(0.12) where start + j < n {
                let t = Float(j) / Float(sampleRate)
                s[start + j] += sin(2 * .pi * f * t) * exp(-t * 40) * amp
            }
        }
        finish(&s, volume: 0.7)
        return s
    }

    private static func explosion(_ seconds: Double, seed: UInt64, volume: Float, brightness: Float) -> [Float] {
        let n = count(seconds)
        var noise = Noise(seed: seed)
        var lp = OnePole(cutoff: 900 * brightness)
        var lp2 = OnePole(cutoff: 180)
        var s = [Float](repeating: 0, count: n)
        var phase: Float = 0
        var rng = SeededRandom(seed: seed &+ 77)
        for i in 0..<n {
            let t = Float(i) / Float(sampleRate)
            let r = noise.next()
            phase += 2 * .pi * (38 + 60 * exp(-t * 6)) / Float(sampleRate)
            let boom = sin(phase) * exp(-t * 3.2) * 1.3
            let rumble = lp2.lowpass(r) * exp(-t * 1.8) * 3
            let blast = lp.lowpass(r) * exp(-t * 7) * 2.2
            let crackle = rng.unit() > 0.996 ? r * exp(-t * 2.5) * 1.5 : 0
            s[i] = boom + rumble + blast + crackle + r * exp(-t * 60) * 0.8
        }
        finish(&s, volume: volume)
        return s
    }

    private static func earRing() -> [Float] {
        let n = count(3.2)
        var s = [Float](repeating: 0, count: n)
        for i in 0..<n {
            let t = Float(i) / Float(sampleRate)
            let env = min(1, t * 20) * exp(-t * 0.9)
            s[i] = (sin(2 * .pi * 3700 * t) + sin(2 * .pi * 3711 * t) * 0.6) * env * 0.5
        }
        finish(&s, volume: 0.45)
        return s
    }

    /// Burning wood: a low rumble with sharp random pops.
    private static func crackle(_ seconds: Double, seed: UInt64) -> [Float] {
        let n = count(seconds)
        var noise = Noise(seed: seed)
        var lp = OnePole(cutoff: 500)
        var s = [Float](repeating: 0, count: n)
        var pop: Float = 0
        for i in 0..<n {
            let p = Float(i) / Float(n)
            let env = min(1, p * 10) * min(1, (1 - p) * 4)
            let r = noise.next()
            if abs(r) > 0.995 { pop = 1 }
            pop *= 0.992
            s[i] = (lp.lowpass(noise.next()) * 0.6 + noise.next() * pop * 0.8) * env
        }
        finish(&s, volume: 0.45)
        return s
    }

    private static func hiss(_ seconds: Double, seed: UInt64) -> [Float] {
        let n = count(seconds)
        var noise = Noise(seed: seed)
        var hp = OnePole(cutoff: 2000)
        var s = [Float](repeating: 0, count: n)
        for i in 0..<n {
            let p = Float(i) / Float(n)
            let env = min(1, p * 8) * (1 - p)
            s[i] = hp.highpass(noise.next()) * env * 0.9
        }
        finish(&s, volume: 0.5)
        return s
    }

    // MARK: - Menu music

    /// A seamless 20 second loop in A minor: pad, bass, kick, hats and a plucked arpeggio with echo.
    static func menuMusic() -> [Float] {
        let bpm: Float = 96
        let beat = 60 / bpm
        let bars = 8
        let total = Int(Float(bars * 4) * beat * Float(sampleRate))
        var s = [Float](repeating: 0, count: total)
        let chords: [[Float]] = [[220, 261.63, 329.63], [174.61, 220, 261.63], [261.63, 329.63, 392], [196, 246.94, 293.66]]
        let roots: [Float] = [110, 87.31, 130.81, 98]
        var noise = Noise(seed: 4242)
        var hatHP = OnePole(cutoff: 7000)
        var padLP = OnePole(cutoff: 1400)
        let barSamples = Int(4 * beat * Float(sampleRate))
        for i in 0..<total {
            let t = Float(i) / Float(sampleRate)
            let bar = i / barSamples
            let chord = chords[(bar / 2) % 4]
            let root = roots[(bar / 2) % 4]
            let inBar = Float(i % (barSamples * 2)) / Float(barSamples * 2)
            // Pad: detuned saws, slow swell per chord.
            var pad: Float = 0
            for (k, f) in chord.enumerated() {
                for d: Float in [-0.6, 0.6] {
                    let ph = (f * (1 + d / 400) * t + Float(k) * 0.13).truncatingRemainder(dividingBy: 1)
                    pad += (ph * 2 - 1) * 0.06
                }
            }
            let swell = min(1, inBar * 6) * (1 - max(0, inBar - 0.9) * 6)
            var v = padLP.lowpass(pad) * swell * 0.9
            // Bass: eighth notes on the root.
            let beatPos = t / beat
            let eighth = (beatPos * 2).truncatingRemainder(dividingBy: 1)
            let bassEnv = exp(-eighth * 5)
            v += (sin(2 * .pi * root * t) + 0.3 * sin(4 * .pi * root * t)) * bassEnv * 0.22
            // Kick on 1 and 3, hats on the off beats.
            let beatFrac = beatPos.truncatingRemainder(dividingBy: 1)
            let beatIndex = Int(beatPos) % 4
            if beatIndex % 2 == 0 {
                let kt = beatFrac * beat
                v += sin(2 * .pi * (45 + 90 * exp(-kt * 30)) * kt) * exp(-kt * 9) * 0.45
            }
            let hatPhase = (beatPos + 0.5).truncatingRemainder(dividingBy: 1)
            v += hatHP.highpass(noise.next()) * exp(-hatPhase * beat * 60) * 0.08
            s[i] = v
        }
        // Arpeggio with a wrapped echo so the loop joins cleanly.
        let step = Int(beat / 4 * Float(sampleRate))
        let pattern = [0, 1, 2, 1, 0, 2, 1, 2]
        let echo = Int(beat * 0.75 * Float(sampleRate))
        var noteIndex = 0
        for start in stride(from: 0, to: total, by: step) {
            let bar = start / barSamples
            let chord = chords[(bar / 2) % 4]
            let f = chord[pattern[noteIndex % pattern.count]] * 2
            noteIndex += 1
            let length = Int(0.22 * sampleRate)
            for j in 0..<length {
                let t = Float(j) / Float(sampleRate)
                let v = (sin(2 * .pi * f * t) + 0.25 * sin(4 * .pi * f * t)) * exp(-t * 18) * 0.07
                s[(start + j) % total] += v
                s[(start + j + echo) % total] += v * 0.45
                s[(start + j + echo * 2) % total] += v * 0.2
            }
        }
        for i in 0..<total { s[i] = tanh(s[i] * 1.1) * 0.8 }
        return s
    }

    // MARK: - Match and campaign music

    /// A tense loop for matches: a low drone, pulsing sixteenth bass, toms and a sparse bell, quiet enough to hear footsteps over.
    static func matchMusic() -> [Float] {
        loop(bpm: 112, bars: 8, seed: 7171,
             chords: [[146.83, 174.61, 220], [116.54, 146.83, 174.61], [130.81, 164.81, 196], [110, 138.59, 164.81]],
             roots: [73.42, 58.27, 65.41, 55], padLevel: 0.6, padCutoff: 700, sixteenthBass: true, snare: false,
             toms: true, arpLevel: 0.035, arpEvery: 2)
    }

    /// A marching loop for the campaign: snare rolls, a firm bass and a brighter arpeggio.
    static func campaignMusic() -> [Float] {
        loop(bpm: 100, bars: 8, seed: 9191,
             chords: [[196, 233.08, 293.66], [155.56, 196, 233.08], [174.61, 220, 261.63], [146.83, 185, 220]],
             roots: [98, 77.78, 87.31, 73.42], padLevel: 0.8, padCutoff: 1200, sixteenthBass: false, snare: true,
             toms: false, arpLevel: 0.06, arpEvery: 1)
    }

    /// The shared recipe of the loops: a pad per chord (two bars each), bass, drums and an echoed arpeggio that wraps around.
    private static func loop(bpm: Float, bars: Int, seed: UInt64, chords: [[Float]], roots: [Float], padLevel: Float,
                             padCutoff: Float, sixteenthBass: Bool, snare: Bool, toms: Bool, arpLevel: Float, arpEvery: Int) -> [Float] {
        let beat = 60 / bpm
        let total = Int(Float(bars * 4) * beat * Float(sampleRate))
        let barSamples = Int(4 * beat * Float(sampleRate))
        var s = [Float](repeating: 0, count: total)
        var noise = Noise(seed: seed)
        var hatHP = OnePole(cutoff: 7000)
        var snareHP = OnePole(cutoff: 1800)
        var padLP = OnePole(cutoff: padCutoff)
        for i in 0..<total {
            let t = Float(i) / Float(sampleRate)
            let bar = i / barSamples
            let chord = chords[(bar / 2) % chords.count]
            let root = roots[(bar / 2) % roots.count]
            let inPair = Float(i % (barSamples * 2)) / Float(barSamples * 2)
            var pad: Float = 0
            for (k, f) in chord.enumerated() {
                for d: Float in [-0.7, 0.7] {
                    let ph = (f * (1 + d / 400) * t + Float(k) * 0.17).truncatingRemainder(dividingBy: 1)
                    pad += (ph * 2 - 1) * 0.05
                }
            }
            let swell = min(1, inPair * 5) * (1 - max(0, inPair - 0.9) * 6)
            var v = padLP.lowpass(pad) * swell * padLevel
            // A drone an octave under the root keeps the tension.
            v += sin(2 * .pi * root / 2 * t) * 0.08
            let beatPos = t / beat
            let division: Float = sixteenthBass ? 4 : 2
            let pulse = (beatPos * division).truncatingRemainder(dividingBy: 1)
            v += (sin(2 * .pi * root * t) + 0.35 * sin(4 * .pi * root * t)) * exp(-pulse * 6) * (sixteenthBass ? 0.16 : 0.22)
            let beatFrac = beatPos.truncatingRemainder(dividingBy: 1)
            let beatIndex = Int(beatPos) % 4
            let kt = beatFrac * beat
            if beatIndex == 0 || (beatIndex == 2 && !toms) {
                v += sin(2 * .pi * (45 + 90 * exp(-kt * 30)) * kt) * exp(-kt * 9) * 0.42
            }
            if toms && (beatIndex == 2 || (beatIndex == 3 && beatFrac > 0.5)) {
                let tt = beatIndex == 3 ? (beatFrac - 0.5) * beat : kt
                v += sin(2 * .pi * (beatIndex == 3 ? 95 : 120) * tt) * exp(-tt * 12) * 0.25
            }
            if snare && beatIndex % 2 == 1 {
                v += snareHP.highpass(noise.next()) * exp(-kt * 22) * 0.22 + sin(2 * .pi * 190 * kt) * exp(-kt * 30) * 0.1
            } else if snare && bar % 2 == 1 && beatIndex == 3 {
                // A short roll into the next bar.
                let roll = (beatFrac * 8).truncatingRemainder(dividingBy: 1)
                v += snareHP.highpass(noise.next()) * exp(-roll * 4) * 0.06 * beatFrac
            }
            let hatPhase = (beatPos * 2).truncatingRemainder(dividingBy: 1)
            v += hatHP.highpass(noise.next()) * exp(-hatPhase * beat * 70) * 0.05
            s[i] = v
        }
        let step = Int(beat / 2 * Float(sampleRate)) * arpEvery
        let pattern = [0, 2, 1, 2, 0, 1, 2, 1]
        let echo = Int(beat * 0.75 * Float(sampleRate))
        var noteIndex = 0
        for start in stride(from: 0, to: total, by: step) {
            let chord = chords[(start / barSamples / 2) % chords.count]
            let f = chord[pattern[noteIndex % pattern.count]] * 2
            noteIndex += 1
            let length = Int(0.3 * sampleRate)
            for j in 0..<length {
                let t = Float(j) / Float(sampleRate)
                let v = (sin(2 * .pi * f * t) + 0.3 * sin(6 * .pi * f * t)) * exp(-t * 12) * arpLevel
                s[(start + j) % total] += v
                s[(start + j + echo) % total] += v * 0.4
            }
        }
        for i in 0..<total { s[i] = tanh(s[i] * 1.1) * 0.8 }
        return s
    }
}
