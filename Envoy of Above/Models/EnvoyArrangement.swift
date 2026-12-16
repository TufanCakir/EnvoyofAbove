//
//  EnvoyArrangement.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import Foundation

nonisolated struct ScoreEvent {
    let voice: Voice
    let start, gate: Int
    let midi: Int
    let gain, pan: Float
    let seed: UInt64
}

nonisolated struct EnvoyArrangement {
    static let names = [
        "Intro", "Build", "Theme", "Drop", "Break", "Rise", "Final drop",
        "Outro",
    ]
    let sections: [Int]
    let events: [ScoreEvent]

    init(_ song: EnvoyScore, rate: Double) {
        let sources = song.sources
        let config = song.settings
        let degrees =
            (song.scale ?? (song.fusion?.dominant ?? song.look).style.scale)
            .notes
        let frames = rate * 15 / config.bpm
        let count = song.beats * 4
        var random = MusicRandom(state: song.seed)
        // Keep phrase choices independent of performance jitter and edited drum steps.
        var phrase = MusicRandom(state: song.seed ^ 0xC0FFEE)
        let answer = Int(phrase.unit() * 3)
        let pickup = Int(phrase.unit() * 4)
        let bassTurn = Int(phrase.unit() * 3)
        var notes: [ScoreEvent] = []
        var plan: [Int] = []
        let parts = (0..<8).map { index in
            sources.reduce(0.0) {
                $0 + Double($1.look.style.sections[index]) * $1.weight
            }
        }
        let total = parts.reduce(0, +)
        var end = 0.0
        for i in 0..<8 {
            end += parts[i] / total * Double(song.bars)
            let limit =
                song.bars >= 8
                ? min(
                    song.bars - 7 + i,
                    max(plan.count + 1, Int(end.rounded()))
                ) : Int(end.rounded())
            while plan.count < limit { plan.append(i) }
        }
        sections = plan
        let solo = song.patches.values.contains { $0.solo }
        let energy = [0.26, 0.54, 0.78, 0.96, 0.31, 0.69, 1, 0.39]
        func pitch(_ degree: Int) -> Int {
            let octave = Int(floor(Double(degree) / 7))
            return config.root + 12 * octave + degrees[degree - octave * 7]
        }
        for bar in 0..<song.bars {
            let part = plan[bar]
            let ending = bar + 1 == song.bars || plan[bar + 1] != part
            let drive = energy[part] * (0.32 + song.intensity * 0.85)
            let build = part == 1 || part == 5
            let drop = part == 3 || part == 6
            let fraction = Double(bar) / Double(max(1, song.bars - 1))
            // Each role draws from the same weighted palette on one shared musical clock.
            func choose() -> EnvoyAudioLook {
                var point = random.unit()
                for (i, source) in sources.enumerated() {
                    let target =
                        i == sources.count - 1
                        ? fraction : (i == 0 ? 1 - fraction : 0)
                    point -=
                        source.weight * (1 - song.morph) + target * song.morph
                    if point <= 0 { return source.look }
                }
                return sources.last?.look ?? song.look
            }
            let rhythm = choose().style
            let melody = choose().style
            let bass = choose().style
            let harmony = choose()
            let progression =
                song.custom?.progression ?? harmony.settings.progression
            let cadence = part == 7 && bar == song.bars - 1
            let offset = cadence ? 0 : progression[bar % progression.count]
            let root =
                (-14...14).min {
                    abs(pitch($0) - config.root - offset)
                        < abs(pitch($1) - config.root - offset)
                } ?? 0
            let chord = [root, root + 2, root + 4, root + 6]
            let kick: Voice = rhythm.bass == .industrial ? .hardKick : .kick
            let drumLevel = config.drums * min(1.1, drive + 0.28)
            for step in 0..<count {
                let index = bar * count + step
                func add(
                    _ voice: Voice,
                    _ midi: Int,
                    _ length: Double,
                    _ volume: Double,
                    _ pan: Double = 0
                ) {
                    let jitter = random.unit()
                    let velocity = random.unit()
                    let salt = random.state
                    let patch = song.patches[voice] ?? voice.patch
                    guard !patch.mute, !solo || patch.solo, volume > 0 else {
                        return
                    }
                    let delay =
                        step % 4 == 0 ? 0 : (jitter - 0.5) * rate * 0.007
                    notes.append(
                        .init(
                            voice: voice,
                            start: Int(
                                (Double(index) * frames + delay).rounded()
                            ),
                            gate: max(1, Int(length * frames)),
                            midi: midi,
                            gain: Float(
                                volume * (0.92 + 0.12 * velocity) * patch.gain
                            ),
                            pan: Float(pan),
                            seed: salt
                        )
                    )
                }
                func hit(_ bits: UInt16) -> Bool { bits & (1 << step) != 0 }
                func drum(
                    _ voice: Voice,
                    _ active: Bool,
                    _ length: Double,
                    _ gain: Double,
                    _ pan: Double = 0
                ) {
                    if song.steps[voice] == nil && active {
                        add(voice, 48, length, gain * drumLevel, pan)
                    }
                }
                for voice in Voice.allCases where voice.drum {
                    if let bits = song.steps[voice], hit(bits) {
                        add(
                            voice,
                            48,
                            voice == .riser ? Double(count) : 2,
                            0.45 * config.drums
                        )
                    }
                }
                if step == 0 {
                    for (n, degree) in chord.prefix(part == 4 ? 4 : 3)
                        .enumerated()
                    {
                        add(
                            harmony.style.harmony,
                            pitch(degree + 7),
                            Double(count) * 0.96,
                            (0.064 + config.atmosphere * 0.08)
                                * (drop ? 0.72 : 1),
                            Double(n - 1) * 0.26
                        )
                    }
                    drum(
                        .impact,
                        bar == 0 || (drop && plan[bar - 1] != part),
                        7,
                        0.51
                    )
                    drum(.riser, build && ending, Double(count), 0.23)
                    drum(.downlift, bar > 0 && plan[bar - 1] != part, 6, 0.16)
                    if part == 4 { add(.noise, 60, Double(count), 0.031) }
                }
                let pulse = drive > 0.38 && part != 7
                drum(kick, pulse && hit(rhythm.kick), 2.4, 0.83)
                drum(.snare, pulse && hit(rhythm.snare), 1.65, 0.41)
                drum(
                    .clap,
                    pulse && step % 8 == 4 && rhythm.lead != .brass,
                    1.5,
                    0.24,
                    0.12
                )
                drum(
                    .closedHat,
                    pulse && (step % 2 == 0 || (drop && step % 4 == 3)),
                    0.46,
                    step % 4 == 0 ? 0.11 : 0.075,
                    -0.23
                )
                drum(.openHat, pulse && step % 8 == 6, 1.85, 0.105, 0.28)
                drum(.metal, drive > 0.63 && step % 8 == 3, 0.91, 0.087, 0.35)
                drum(
                    .tom,
                    ending && step >= count - 4 && step % 2 == 0,
                    1.8,
                    0.28,
                    step % 4 == 0 ? -0.35 : 0.35
                )
                if build && ending && step >= count / 2 {
                    drum(
                        .snare,
                        true,
                        0.83,
                        0.07 + 0.25 * Double(step) / Double(count)
                    )
                } else {
                    drum(
                        .snare,
                        pulse && bar % 2 == 1 && step == count - 3,
                        0.6,
                        0.085
                    )
                }
                if (pulse && hit(bass.bassSteps)) || (!pulse && step == 0) {
                    let turn = [4, 7, 2][(bassTurn + bar / 2) % 3]
                    let degree =
                        step == count - 1
                        ? root + 6 : root + (step % 8 == 6 ? turn : 0)
                    add(
                        bass.bass,
                        pitch(degree),
                        pulse ? 1.42 : 5,
                        config.bass * (0.18 + drive * 0.2)
                    )
                    if drop && bass.bass != .sub {
                        add(.sub, pitch(root), 1.5, 0.15)
                    }
                }
                let motifIndex = step / 2
                if part == 0 && step == count - 2 && ending {
                    add(.pluck, pitch(13), 1.65, 0.12)
                }
                if part != 0 && part != 7
                    && (step % 2 == 0 || (bar % 2 == 1 && step == count - 1))
                {
                    var note = melody.motif[motifIndex % 8]
                    if step % 4 == 0 {
                        note = chord[(motifIndex / 2 + bar + answer) % 3]
                    } else if (bar + motifIndex) % 4 == 0 {
                        note += answer - 1
                    }
                    if part == 6 && motifIndex % 2 == 1 { note += 2 }
                    if ending && step >= count - 2 { note = 0 }
                    let breathe =
                        step % 4 == 2
                        && ((motifIndex + bar + pickup) % 5 == 0 || part == 4)
                    if !breathe {
                        let length =
                            step % 4 == 0 ? (part == 4 ? 3.75 : 1.94) : 1.25
                        add(
                            melody.lead,
                            pitch(14 + note),
                            length,
                            config.lead * (0.17 + drive * 0.12)
                        )
                    }
                    if (part == 2 || part == 6) && step % 4 == 2 {
                        add(
                            .pluck,
                            pitch(chord[2 - (motifIndex / 2) % 3] + 7),
                            2.75,
                            0.105,
                            -0.31
                        )
                    }
                }
                if (drive > 0.51 || build) && (step % 2 == 1 || drop) {
                    let pattern = [0, 2, 1, 2, 0, 1, 2, 1]
                    add(
                        .arp,
                        pitch(chord[pattern[(step + bar) % 8]] + 14),
                        0.76,
                        0.083,
                        step % 2 == 0 ? -0.44 : 0.44
                    )
                }
            }
        }
        events = notes
    }
}
