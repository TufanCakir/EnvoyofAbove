//
//  EnvoyAudioFusion.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import Foundation

nonisolated struct EnvoyAudioFusion: Equatable, Codable, Sendable {
    struct Source: Equatable, Codable, Sendable {
        var look: EnvoyAudioLook
        var weight: Double
    }

    var sources: [Source]
    var seed: UInt64

    init(sources: [Source], seed: UInt64 = 42) {
        self.sources = sources
        self.seed = seed
    }

    init(
        primary: EnvoyAudioLook = .battle,
        secondary: EnvoyAudioLook = .divine,
        blend: Double = 0.5
    ) {
        let t = blend.isFinite ? min(1, max(0, blend)) : 0.5
        self.init(sources: [
            .init(look: primary, weight: 1 - t),
            .init(look: secondary, weight: t),
        ])
    }

    var normalized: [Source] {
        let valid = sources.filter { $0.weight.isFinite && $0.weight > 0 }
        guard let maximum = valid.map(\.weight).max() else {
            return [.init(look: sources.first?.look ?? .hellfire, weight: 1)]
        }
        let total = valid.reduce(0.0) { $0 + $1.weight / maximum }
        return EnvoyAudioLook.allCases.compactMap { look in
            let sum = valid.filter { $0.look == look }.reduce(0.0) {
                $0 + $1.weight / maximum
            }
            return sum > 0 ? Source(look: look, weight: sum / total) : nil
        }
    }

    var primary: EnvoyAudioLook {
        get { sources.first?.look ?? .hellfire }
        set {
            if sources.isEmpty {
                sources.append(.init(look: newValue, weight: 1))
            } else {
                sources[0].look = newValue
            }
        }
    }

    var secondary: EnvoyAudioLook {
        get { sources.count > 1 ? sources[1].look : .divine }
        set {
            if sources.isEmpty {
                sources.append(.init(look: .hellfire, weight: 1))
            }
            if sources.count == 1 {
                sources.append(.init(look: newValue, weight: 1))
            } else {
                sources[1].look = newValue
            }
        }
    }

    var blend: Double {
        get {
            guard sources.count >= 2 else { return 0 }
            let total = sources[0].weight + sources[1].weight
            return total > 0 ? sources[1].weight / total : 0.5
        }
        set {
            let t = newValue.isFinite ? min(1, max(0, newValue)) : 0.5
            if sources.count < 2 { secondary = .divine }
            sources[0].weight = 1 - t
            sources[1].weight = t
        }
    }

    var dominant: EnvoyAudioLook {
        normalized.max { $0.weight < $1.weight }?.look ?? .hellfire
    }
    var name: String {
        normalized.map { $0.look.rawValue }.joined(separator: " × ")
    }

    var settings: EnvoyAudioSettings {
        let parts = normalized
        func mean(_ path: KeyPath<EnvoyAudioSettings, Double>) -> Double {
            parts.reduce(0) { $0 + $1.look.settings[keyPath: path] * $1.weight }
        }
        var result = dominant.settings
        result.bpm = mean(\.bpm)
        result.drive = mean(\.drive)
        result.bass = mean(\.bass)
        result.lead = mean(\.lead)
        result.drums = mean(\.drums)
        result.atmosphere = mean(\.atmosphere)
        return result
    }

    static func random(seed: UInt64, count: Int = 3) -> Self {
        var rng = MusicRandom(state: seed)
        var pool = EnvoyAudioLook.allCases
        let parts = (0..<min(pool.count, max(2, count))).map { _ in
            Source(
                look: pool.remove(at: Int(rng.unit() * Double(pool.count))),
                weight: 0.1 + rng.unit()
            )
        }
        return .init(sources: parts, seed: seed)
    }
}

nonisolated struct MusicRandom {
    var state: UInt64
    mutating func unit() -> Double {
        state &+= 0x9E37_79B9_7F4A_7C15
        var x = state
        x = (x ^ (x >> 30)) &* 0xBF58_476D_1CE4_E5B9
        x = (x ^ (x >> 27)) &* 0x94D0_49BB_1331_11EB
        return Double((x ^ (x >> 31)) >> 11) / 9_007_199_254_740_992
    }
}
