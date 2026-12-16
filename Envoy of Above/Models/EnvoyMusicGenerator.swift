//
//  EnvoyMusicGenerator.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 15.12.26.
//

import Foundation

nonisolated enum EnvoyMusicGenerator {

    // MARK: - Rendered Audio

    struct RenderedAudio: Sendable {

        let sampleRate: Double
        let left: [Float]
        let right: [Float]

        var duration: Double {
            Double(left.count) / sampleRate
        }
    }

    // MARK: - Errors

    enum GeneratorError: LocalizedError {

        case invalidConfiguration

        var errorDescription: String? {
            "Invalid music generator configuration."
        }
    }

    static func generate(
        look: EnvoyAudioLook,
        sampleRate: Double = 44100,
        bars: Int = 16,
        seed: UInt64 = 42
    ) throws -> RenderedAudio {
        try generate(
            score: .init(look: look, seed: seed, bars: bars),
            sampleRate: sampleRate
        )
    }

    static func generate(
        settings: EnvoyAudioSettings,
        sampleRate: Double = 44100,
        bars: Int = 16,
        seed: UInt64 = 42
    ) throws -> RenderedAudio {
        let look =
            EnvoyAudioLook.allCases.first { $0.settings == settings }
            ?? .hellfire
        return try generate(
            score: .init(look: look, seed: seed, bars: bars, custom: settings),
            sampleRate: sampleRate
        )
    }

    static func generate(score: EnvoyScore, sampleRate: Double = 44100) throws
        -> RenderedAudio
    {
        var left: [Float] = []
        var right: [Float] = []
        try render(score, rate: sampleRate) { l, r, total in
            if left.isEmpty {
                left.reserveCapacity(total)
                right.reserveCapacity(total)
            }
            left.append(contentsOf: l)
            right.append(contentsOf: r)
        }
        return .init(sampleRate: sampleRate, left: left, right: right)
    }

    // One bar at a time. Voice tails and effect state carry across bar boundaries.
    static func render(
        _ score: EnvoyScore,
        rate: Double,
        consume: ([Float], [Float], Int) throws -> Void
    ) throws {
        let settings = score.settings
        guard (22050...96000).contains(rate), (40...240).contains(settings.bpm),
            (1...128).contains(score.bars), (3...4).contains(score.beats),
            (0...96).contains(settings.root), !settings.progression.isEmpty,
            settings.progression.allSatisfy({ (-24...24).contains($0) }),
            [
                settings.drive, settings.bass, settings.lead,
                settings.atmosphere, settings.drums,
                score.morph, score.intensity,
            ].allSatisfy(\.isFinite)
        else { throw GeneratorError.invalidConfiguration }
        let total = Int((score.duration * rate).rounded())
        let barFrames = score.duration * rate / Double(score.bars)
        let arrangement = EnvoyArrangement(score, rate: rate)
        let events = arrangement.events.sorted { $0.start < $1.start }
        var synth = EnvoySynth(rate: rate, song: score)
        var master = EnvoyMaster(score, rate: rate)
        let overlap = Int(rate * 0.006)
        var eventIndex = 0
        var mix: [StereoFrame] = []
        var kicks: [StereoFrame] = []
        for bar in 0..<score.bars {
            try Task.checkCancellation()
            let start = Int((Double(bar) * barFrames).rounded())
            let end =
                bar == score.bars - 1
                ? total : Int((Double(bar + 1) * barFrames).rounded())
            let length = end - start
            if mix.count < length {
                mix += repeatElement(.zero, count: length - mix.count)
            }
            if kicks.count < length {
                kicks += repeatElement(.zero, count: length - kicks.count)
            }
            while eventIndex < events.count && events[eventIndex].start < end {
                let event = events[eventIndex]
                eventIndex += 1
                let samples = try synth.sound(event)
                let offset = event.start - start
                let gain =
                    StereoFrame(1 - max(0, event.pan), 1 + min(0, event.pan))
                    * event.gain
                func accumulate(_ bus: inout [StereoFrame]) {
                    let needed = samples.count + offset
                    if bus.count < needed {
                        bus += repeatElement(.zero, count: needed - bus.count)
                    }
                    for i in samples.indices {
                        bus[offset + i] += samples[i] * gain
                    }
                }
                if event.voice == .kick || event.voice == .hardKick {
                    accumulate(&kicks)
                } else {
                    accumulate(&mix)
                }
            }
            var left = [Float](repeating: 0, count: length)
            var right = left
            for i in 0..<length {
                if i & 8191 == 0 { try Task.checkCancellation() }
                let y = master.process(mix[i], kick: kicks[i])
                let fade = min(
                    1,
                    Float(min(start + i, total - start - i - 1))
                        / Float(overlap)
                )
                left[i] = y.x * fade
                right[i] = y.y * fade
            }
            try consume(left, right, total)
            mix.removeFirst(length)
            kicks.removeFirst(length)
        }
    }
}
