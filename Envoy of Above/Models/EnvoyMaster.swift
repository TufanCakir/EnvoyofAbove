//
//  EnvoyMaster.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import Foundation

nonisolated struct StereoDelayLine {
    var ring: [StereoFrame]
    var cursor = 0

    init(_ count: Int) { ring = .init(repeating: .zero, count: max(2, count)) }

    mutating func process(_ input: StereoFrame, feedback: Float) -> StereoFrame
    {
        let y = ring[cursor]
        ring[cursor] = input + StereoFrame(y.y, y.x) * feedback
        cursor = cursor + 1 == ring.count ? 0 : cursor + 1
        return y
    }

    func tap(_ samples: Float) -> StereoFrame {
        let whole = Int(samples)
        let a = (cursor + ring.count - whole) % ring.count
        let b = a == 0 ? ring.count - 1 : a - 1
        return ring[a] + (ring[b] - ring[a]) * (samples - Float(whole))
    }
}

nonisolated struct DynamicsBand {
    var envelope: Float = 0
    mutating func compress(
        _ input: StereoFrame,
        limit: Float,
        amount: Float,
        release: Float
    ) -> StereoFrame {
        envelope = max(max(abs(input.x), abs(input.y)), envelope * release)
        return input * (1 - amount * max(0, 1 - limit / max(0.00001, envelope)))
    }
}

nonisolated struct EnvoyMaster {
    let hp, lp, lowSplit, highSplit, release, sideRelease, sampleRate: Float
    let eq: SIMD4<Float>
    let a2: Float
    let controls: MasterSettings
    let drive, space: Float
    var bass = StereoFrame.zero, middle = StereoFrame.zero
    var dc = StereoFrame.zero, filtered = StereoFrame.zero
    var z1 = StereoFrame.zero, z2 = StereoFrame.zero
    var allpass = StereoFrame.zero, second = StereoFrame.zero
    var low = DynamicsBand(), mid = DynamicsBand(), high = DynamicsBand(),
        bus = DynamicsBand()
    var duck: Float = 0
    var phase: Float = 0
    var modulation, echo, roomA, roomB, roomC: StereoDelayLine

    init(_ score: EnvoyScore, rate: Double) {
        controls = score.master
        let m = score.master
        sampleRate = Float(rate)
        func coefficient(_ frequency: Double) -> Float {
            Float(1 - exp(-2 * .pi * min(frequency / rate, 0.46)))
        }
        hp = coefficient(m.highPass)
        lp = coefficient(m.lowPass)
        lowSplit = coefficient(165)
        highSplit = coefficient(3200)
        release = Float(exp(-1 / (0.095 * rate)))
        sideRelease = Float(exp(-1 / (0.105 * rate)))
        let w = 2 * Double.pi * min(0.45, m.eqFrequency / rate)
        let a = pow(10, m.eqGain / 40)
        let alpha = sin(w) / (2 * m.eqQ)
        let norm = 1 + alpha / a
        eq = SIMD4(
            Float((1 + alpha * a) / norm),
            Float(-2 * cos(w) / norm),
            Float((1 - alpha * a) / norm),
            Float(-2 * cos(w) / norm)
        )
        a2 = Float((1 - alpha / a) / norm)
        modulation = .init(Int(rate * 0.04))
        echo = .init(Int(rate * 45 / score.settings.bpm))
        roomA = .init(Int(rate * 0.0297))
        roomB = .init(Int(rate * 0.0371))
        roomC = .init(Int(rate * 0.0437))
        space = Float(score.space)
        drive = Float(m.saturation * (0.85 + score.settings.drive * 0.11))
    }

    mutating func process(_ music: StereoFrame, kick: StereoFrame)
        -> StereoFrame
    {
        let m = controls
        duck = max(duck * sideRelease, min(1, abs(kick.x) * 2.4))
        let dry = music * (1 - duck * Float(m.sidechain))
        let lfo = sinf(phase)
        phase += 1.07 / sampleRate
        let chorus = modulation.tap(sampleRate * (0.017 + lfo * 0.003))
        let flange = modulation.tap(
            sampleRate * (0.002 + 0.0016 * sinf(phase * 2.31))
        )
        _ = modulation.process(dry, feedback: 0.14)
        let coefficient = 0.52 + lfo * 0.31
        let first = allpass - dry * coefficient
        allpass = dry + first * coefficient
        let phased = second - first * coefficient
        second = first + phased * coefficient
        let wet =
            dry + phased * Float(m.phaser) + flange * Float(m.flanger)
            + StereoFrame(chorus.y, chorus.x) * Float(m.chorus)
        let repeats = echo.process(wet, feedback: 0.31)
        let room =
            roomA.process(wet, feedback: 0.68)
            + roomB.process(wet, feedback: 0.72)
            + roomC.process(wet, feedback: 0.65)
        let input =
            wet + kick + repeats * Float(m.delay) + room
            * (Float(m.reverb) * (0.23 + space))
        dc += (input - dc) * hp
        filtered += (input - dc - filtered) * lp
        let equalized = filtered * eq.x + z1
        z1 = filtered * eq.y - equalized * eq.w + z2
        z2 = filtered * eq.z - equalized * a2
        bass += (equalized - bass) * lowSplit
        middle += (equalized - middle) * highSplit
        let amount = Float(m.multiband)
        let b = low.compress(
            bass,
            limit: 0.39,
            amount: amount,
            release: release
        )
        let c = mid.compress(
            middle - bass,
            limit: 0.32,
            amount: amount,
            release: release
        )
        let h = high.compress(
            equalized - middle,
            limit: 0.19,
            amount: amount,
            release: release
        )
        let mix = bus.compress(
            b + c + h,
            limit: 0.57,
            amount: Float(m.compressor),
            release: release
        )
        let center = (mix.x + mix.y) * 0.5
        let side = (mix.x - mix.y) * Float(m.width * 0.5)
        let x =
            StereoFrame(center + side, center - side)
            * (drive * Float(m.output))
        let peak = Float(min(0.98, m.ceiling))
        let y = StereoFrame(tanhf(x.x), tanhf(x.y))
        let result = y * min(1, peak / max(0.001, abs(y.x), abs(y.y)))
        return result.x.isFinite && result.y.isFinite ? result : .zero
    }
}
