//
//  EnvoySynthesis.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import Foundation

typealias StereoFrame = SIMD2<Float>

// Immutable band-limited tables shared by every render worker.
nonisolated enum Oscillators {
    static let size = 2048
    static let sine = (0...size).map {
        Float(sin(Double($0) * 2 * .pi / Double(size)))
    }
    static let saw: [[Float]] = [1, 2, 4, 8, 16, 32, 64, 128].map { harmonics in
        (0...size).map { i in
            var value: Float = 0
            for k in 1...harmonics {
                value += sine[(i * k) & 2047] * (0.62 / Float(k))
            }
            return value
        }
    }

    static func sample(_ table: [Float], _ phase: Float) -> Float {
        let x = (phase - floorf(phase)) * 2048
        let integer = Int(x)
        let i = integer & 2047
        return table[i] + (x - Float(integer)) * (table[i + 1] - table[i])
    }
}

nonisolated struct EnvoySynth {
    struct Key: Hashable {
        let voice: Voice
        let midi, gate: Int
        let variation: UInt64
    }

    let rate: Double
    let song: EnvoyScore
    private var cache: [Key: [StereoFrame]] = [:]
    private var bytes = 0

    init(rate: Double, song: EnvoyScore) {
        self.rate = rate
        self.song = song
    }

    mutating func sound(_ event: ScoreEvent) throws -> [StereoFrame] {
        let voice = event.voice
        let key = Key(
            voice: voice,
            midi: event.midi,
            gate: event.gate,
            variation: voice.drum || voice == .noise ? event.seed & 3 : 0
        )
        if let hit = cache[key] { return hit }
        let patch = song.patches[voice] ?? voice.patch
        let frequency = Float(440 * pow(2, Double(event.midi - 69) / 12))
        let hz = Float(rate)
        let duration = Float(event.gate) / hz
        let release = max(0.004, Float(patch.release))
        let frames = event.gate + Int(release * hz) + 1
        let attack = max(0.0005, Float(patch.attack))
        let decay = max(0.001, Float(patch.decay))
        let sustain = Float(patch.sustain)
        let detune = Float(pow(2, patch.detune / 1200) - 1)
        let width = Float(patch.width)
        let mod = Float(patch.modulation)
        let gain = Float(patch.distortion)
        let cutoff = min(0.21, Float(patch.cutoff * song.brightness / rate))
        let damping = 1.85 - Float(patch.resonance) * 1.64
        let tables = Oscillators.saw
        let band = max(
            0,
            min(7, Int(log2f(hz * 0.44 / max(1, frequency * 1.06))))
        )
        let wave = tables[band]
        let sine = Oscillators.sine
        var rng = MusicRandom(state: song.seed &+ key.variation &* 3761)
        var previous: Float = 0
        var low = StereoFrame.zero
        var high = StereoFrame.zero
        var output = [StereoFrame](repeating: .zero, count: frames)
        for i in 0..<frames {
            if i & 8191 == 0 { try Task.checkCancellation() }
            let t = Float(i) / hz
            let age = min(t, duration)
            let env =
                min(1, age / attack)
                * (sustain + (1 - sustain)
                    * max(0, 1 - max(0, age - attack) / decay))
            let tail = max(0, 1 - max(0, t - duration) / release)
            let p = frequency * t
            let wobble = mod * Oscillators.sample(sine, 5.2 * t)
            let phase = p + wobble * 0.035
            let delta = p * detune
            let mono = Oscillators.sample(sine, phase)
            var center: Float = 0
            var side: Float = 0
            switch voice {
            case .superSaw, .reese, .brass:
                let a = Oscillators.sample(wave, phase - delta)
                let b = Oscillators.sample(wave, phase + delta)
                center = (a + b) * 0.47
                side = (a - b) * 0.45
                if voice == .superSaw {
                    center +=
                        0.28
                        * (Oscillators.sample(wave, phase + delta * 0.52)
                            + Oscillators.sample(wave, phase - delta * 0.44))
                } else if voice == .brass {
                    center +=
                        0.28 * mono + 0.16 * Oscillators.sample(sine, phase * 3)
                } else {
                    center += 0.42 * mono
                }
            case .acid: center = Oscillators.sample(wave, phase + delta) * 1.38
            case .sub:
                center = mono * 0.87 + Oscillators.sample(sine, 2 * p) * 0.11
            case .lead, .industrial, .pluck, .arp:
                let ratio: Float =
                    voice == .industrial ? 1.5 : (voice == .lead ? 2 : 3)
                let index =
                    min(2.4, hz * 0.36 / (ratio * frequency)) * mod * env
                let fm = Oscillators.sample(sine, phase * ratio + delta)
                center =
                    Oscillators.sample(sine, phase + index * fm * 0.32) * 0.74
                center +=
                    Oscillators.sample(wave, phase - delta)
                    * (voice == .pluck ? 0.13 : 0.42)
                side = 0.36 * (mono - Oscillators.sample(sine, phase + delta))
            case .pad, .choir:
                let a = Oscillators.sample(wave, phase - delta)
                let b = Oscillators.sample(wave, phase + delta)
                center = 0.52 * mono + 0.36 * (a + b)
                side = 0.49 * (a - b)
                if voice == .choir {
                    let formant = max(2, roundf(760 / frequency))
                    center +=
                        0.23
                        * Oscillators.sample(
                            sine,
                            phase * formant + wobble * 0.12
                        )
                    center +=
                        0.11
                        * Oscillators.sample(
                            sine,
                            phase * roundf(1190 / frequency)
                        )
                }
            default:
                let noise = Float(rng.unit() * 2 - 1)
                let bright = (noise - previous) * 0.65
                previous = noise
                let time = t * (1 + detune)
                center = Percussion.sample(
                    voice,
                    time,
                    duration,
                    noise,
                    bright,
                    mod
                )
                side = bright * min(1, abs(center)) * 0.8
            }
            if !voice.drum {
                side += 0.11 * Oscillators.sample(sine, phase + delta)
            }
            let raw = StereoFrame(center + side * width, center - side * width)
            // Topology-preserving state-variable filter, with envelope-driven cutoff.
            let sweep: Float =
                voice == .acid ? 0.05 + env * env * 1.9 : 0.58 + 0.42 * env
            let g = tanf(.pi * min(0.42, cutoff * sweep))
            let bandpass = (high + g * (raw - low)) / (1 + g * (g + damping))
            let filtered = low + g * bandpass
            high = 2 * bandpass - high
            low = 2 * filtered - low
            let x = filtered * gain
            let shaped = StereoFrame(tanhf(x.x), tanhf(x.y))
            output[i] = shaped * (env * tail * tail)
        }
        let cost = output.count * MemoryLayout<StereoFrame>.stride
        if bytes + cost < 20 * 1024 * 1024 {
            cache[key] = output
            bytes += cost
        }
        return output
    }
}

nonisolated enum Percussion {
    static func sample(
        _ voice: Voice,
        _ t: Float,
        _ gate: Float,
        _ noise: Float,
        _ bright: Float,
        _ mod: Float
    ) -> Float {
        let tau = Float.pi * 2
        switch voice {
        case .kick, .hardKick:
            let phase = 49 * t + (2.1 + mod) * (1 - expf(-62 * t))
            let body = sinf(tau * phase) * expf(-10 * t)
            let click = bright * expf(-330 * t) * 0.6
            return voice == .hardKick
                ? tanhf(body * 3.2) * expf(-4 * t) + click : body * 1.6 + click
        case .snare:
            return noise * expf(-17 * t) + sinf(
                tau * (182 * t + 0.8 * (1 - expf(-48 * t)))
            ) * expf(-26 * t)
        case .clap:
            let slap =
                t < 0.036
                ? expf(-210 * t.truncatingRemainder(dividingBy: 0.012)) : 0
            return bright * (slap + 0.68 * expf(-16 * t))
        case .closedHat, .openHat, .metal:
            let ring =
                sinf(tau * 4781 * t + mod * sinf(tau * 2727 * t))
                * sinf(tau * 3381 * t)
            let slope: Float =
                voice == .closedHat ? 74 : (voice == .metal ? 13 : 18)
            return (bright + ring * (voice == .metal ? 1.5 : 0.48))
                * expf(-slope * t)
        case .tom:
            return sinf(tau * (98 * t + 1.9 * (1 - expf(-35 * t))))
                * expf(-12 * t)
        case .impact:
            return
                (sinf(tau * (39 * t + 2.4 * (1 - expf(-21 * t)))) + noise
                * expf(-6 * t)) * expf(-4 * t)
        case .riser:
            let f = min(1, t / gate)
            return f * f * (noise + 0.4 * sinf(tau * t * (130 + f * 680)))
        case .downlift:
            return expf(-6 * t)
                * (noise + 0.36 * sinf(2600 * (1 - expf(-3 * t))))
        default: return noise
        }
    }
}
