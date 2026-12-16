//
//  EnvoyScore.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import Foundation

nonisolated enum Voice: String, Codable, CaseIterable, Sendable {
    case superSaw, reese, acid, sub, industrial, lead, pluck, pad, choir, brass,
        arp, noise
    case kick, hardKick, snare, clap, closedHat, openHat, tom, impact, riser,
        downlift, metal

    var drum: Bool {
        switch self {
        case .kick, .hardKick, .snare, .clap, .closedHat, .openHat, .tom,
            .impact, .riser, .downlift, .metal:
            true
        default: false
        }
    }

    var patch: VoicePatch {
        switch self {
        case .choir, .pad:
            .init(
                attack: 0.18,
                decay: 0.4,
                sustain: 0.78,
                release: 0.55,
                width: 0.88,
                cutoff: 2100
            )
        case .pluck, .arp:
            .init(
                decay: 0.11,
                sustain: 0.13,
                release: 0.12,
                width: 0.62,
                cutoff: 5600
            )
        case .acid:
            .init(
                decay: 0.13,
                sustain: 0.35,
                cutoff: 1250,
                resonance: 0.79,
                distortion: 1.65
            )
        case .reese, .industrial:
            .init(width: 0.19, cutoff: 920, resonance: 0.31, distortion: 1.9)
        case .sub: .init(width: 0, cutoff: 270)
        case .brass: .init(attack: 0.04, cutoff: 2500, distortion: 1.35)
        default:
            drum
                ? .init(
                    attack: 0.0007,
                    decay: 0.1,
                    sustain: 0.86,
                    release: 0.012,
                    width: 0.15,
                    cutoff: 15500
                ) : .init()
        }
    }
}

nonisolated struct VoicePatch: Equatable, Codable, Sendable {
    var attack = 0.006, decay = 0.16, sustain = 0.64, release = 0.055
    var detune = 7.0, width = 0.46, cutoff = 4200.0, resonance = 0.17
    var modulation = 0.34, distortion = 1.0, gain = 1.0
    var mute = false, solo = false
}

nonisolated enum SongScale: String, CaseIterable, Codable, Sendable {
    case minor, harmonic, dorian, major, phrygian
    var notes: [Int] {
        switch self {
        case .minor: [0, 2, 3, 5, 7, 8, 10]
        case .harmonic: [0, 2, 3, 5, 7, 8, 11]
        case .dorian: [0, 2, 3, 5, 7, 9, 10]
        case .major: [0, 2, 4, 5, 7, 9, 11]
        case .phrygian: [0, 1, 3, 5, 7, 8, 10]
        }
    }
}

nonisolated struct MusicStyle {
    let genre: String
    let scale: SongScale
    let lead, bass, harmony: Voice
    let kick, snare, bassSteps: UInt16
    let motif, sections: [Int]
    let space, brightness: Double

    init(
        _ genre: String,
        _ scale: SongScale,
        _ lead: Voice,
        _ bass: Voice,
        _ harmony: Voice,
        _ kick: UInt16,
        _ snare: UInt16,
        _ bassSteps: UInt16,
        _ motif: [Int],
        _ sections: [Int],
        _ space: Double,
        _ brightness: Double
    ) {
        self.genre = genre
        self.scale = scale
        self.lead = lead
        self.bass = bass
        self.harmony = harmony
        self.kick = kick
        self.snare = snare
        self.bassSteps = bassSteps
        self.motif = motif
        self.sections = sections
        self.space = space
        self.brightness = brightness
    }
}

extension EnvoyAudioLook {
    nonisolated var style: MusicStyle {
        switch self {
        case .hellfire:
            .init(
                "Dark Electro",
                .harmonic,
                .lead,
                .reese,
                .brass,
                0x4141,
                0x1010,
                0x44AD,
                [0, 2, 4, 3, 2, -1, 0, 4],
                [1, 1, 2, 2, 1, 1, 3, 1],
                0.19,
                0.85
            )
        case .divine:
            .init(
                "Epic Trance",
                .minor,
                .superSaw,
                .acid,
                .choir,
                0x1111,
                0x1010,
                0xCCCC,
                [4, 5, 7, 6, 4, 2, 3, 0],
                [2, 2, 3, 2, 2, 1, 3, 1],
                0.43,
                1.15
            )
        case .golden:
            .init(
                "Melodic Electronic",
                .major,
                .pluck,
                .sub,
                .pad,
                0x1151,
                0x1010,
                0x4545,
                [0, 2, 4, 7, 6, 4, 2, 1],
                [1, 1, 3, 1, 1, 1, 2, 1],
                0.34,
                1.1
            )
        case .crimson:
            .init(
                "Industrial Techno",
                .phrygian,
                .brass,
                .industrial,
                .pad,
                0x5111,
                0x1090,
                0x7777,
                [0, 1, 0, 4, 1, 3, 1, 0],
                [1, 2, 1, 3, 1, 1, 3, 1],
                0.12,
                0.76
            )
        case .ash:
            .init(
                "Dark Breakbeat",
                .dorian,
                .pluck,
                .reese,
                .choir,
                0x4941,
                0x1410,
                0x4925,
                [2, 0, -1, 2, 4, 3, 0, -2],
                [2, 1, 2, 2, 2, 1, 2, 1],
                0.36,
                0.68
            )
        case .black:
            .init(
                "Dark Synthwave",
                .minor,
                .superSaw,
                .reese,
                .pad,
                0x1101,
                0x1010,
                0x5555,
                [0, 4, 3, 2, 0, -2, -1, 2],
                [2, 1, 3, 2, 1, 1, 2, 2],
                0.28,
                0.64
            )
        case .battle:
            .init(
                "Electronic Action",
                .harmonic,
                .lead,
                .industrial,
                .brass,
                0x4551,
                0x1050,
                0x6DB5,
                [0, 0, 4, 7, 6, 4, 5, 4],
                [1, 1, 2, 3, 1, 2, 4, 1],
                0.16,
                1.18
            )
        case .cinematic:
            .init(
                "Hybrid Electronic",
                .minor,
                .brass,
                .sub,
                .choir,
                0x0441,
                0x0100,
                0x1141,
                [0, 2, 4, 3, 0, -1, 2, 0],
                [3, 2, 3, 1, 2, 2, 3, 2],
                0.48,
                0.8
            )
        }
    }
}

nonisolated struct MasterSettings: Codable, Equatable, Sendable {
    var highPass = 30.0, lowPass = 17000.0, eqFrequency = 2400.0, eqGain = 1.2,
        eqQ = 0.8
    var compressor = 0.38, sidechain = 0.48, multiband = 0.35, width = 1.0
    var chorus = 0.13, phaser = 0.055, flanger = 0.035, delay = 0.15,
        reverb = 0.12
    var saturation = 1.24, ceiling = 0.89, output = 1.0
}

nonisolated struct EnvoyScore: Equatable, Codable, Sendable {
    var look = EnvoyAudioLook.hellfire
    var fusion: EnvoyAudioFusion?
    var seed: UInt64 = 42
    var bars = 16, beats = 4
    var tempo: Double?
    var key: Int?
    var scale: SongScale?
    var intensity = 0.8, morph = 0.0
    var patches: [Voice: VoicePatch] = [:]
    var steps: [Voice: UInt16] = [:]
    var master = MasterSettings()
    var custom: EnvoyAudioSettings?

    var settings: EnvoyAudioSettings {
        var result = custom ?? fusion?.settings ?? look.settings
        if let tempo { result.bpm = tempo }
        if let key { result.root = key }
        return result
    }

    var duration: Double { Double(bars) * Double(beats) * 60 / settings.bpm }
    var name: String { fusion?.name ?? look.rawValue }
    var sources: [EnvoyAudioFusion.Source] {
        fusion?.normalized ?? [.init(look: look, weight: 1)]
    }
    var space: Double {
        sources.reduce(0) { $0 + $1.look.style.space * $1.weight }
    }
    var brightness: Double {
        sources.reduce(0) { $0 + $1.look.style.brightness * $1.weight }
    }
}
