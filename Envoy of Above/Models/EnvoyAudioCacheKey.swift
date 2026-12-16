//
//  EnvoyAudioCacheKey.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import CryptoKit
import Foundation
import OSLog

nonisolated struct EnvoyAudioCacheKey: Encodable {
    // Bump when synthesis, arrangement, mastering or analysis changes.
    let renderer = 1
    let sampleRate: Double
    let score: EnvoyScore
    let patches: [String: VoicePatch]
    let steps: [String: UInt16]

    init(_ song: EnvoyScore, rate: Double) {
        sampleRate = rate
        // Codable represents enum-keyed dictionaries as unordered, alternating arrays.
        patches = Dictionary(
            uniqueKeysWithValues: song.patches.map {
                ($0.key.rawValue, $0.value)
            }
        )
        steps = Dictionary(
            uniqueKeysWithValues: song.steps.map { ($0.key.rawValue, $0.value) }
        )
        var base = song
        base.patches = [:]
        base.steps = [:]
        score = base
    }

    func digest() throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return SHA256.hash(data: try encoder.encode(self)).map {
            String(format: "%02x", $0)
        }.joined()
    }
}

nonisolated enum AudioTiming {
    static let log = Logger(subsystem: "EnvoyOfAbove", category: "AudioStartup")

    @discardableResult
    static func measure(_ stage: String, from start: ContinuousClock.Instant)
        -> Double
    {
        let elapsed = start.duration(to: .now).components
        let ms =
            Double(elapsed.seconds) * 1000 + Double(elapsed.attoseconds) / 1e15
        log.info(
            "\(stage, privacy: .public) \(ms, format: .fixed(precision: 3)) ms"
        )
        return ms
    }
}
