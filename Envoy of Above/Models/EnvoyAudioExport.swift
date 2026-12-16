//
//  EnvoyAudioExport.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import AVFoundation
import Foundation

nonisolated struct EnvoyAudioExport: Sendable {
    enum Format: String, CaseIterable, Sendable {
        case wav, caf, m4a, aiff
    }

    var format = Format.wav
    var rate = 44100
    var bits = 24
    var stem: Voice?
    var loop = true

    func write(
        _ composition: EnvoyScore,
        progress: @Sendable (Double) -> Void = { _ in }
    ) throws -> URL {
        try Task.checkCancellation()
        guard [44100, 48000, 96000].contains(rate),
            [16, 24, 32].contains(bits),
            format != .m4a || rate <= 48000,
            (1...128).contains(composition.bars),
            (3...4).contains(composition.beats),
            (40...240).contains(composition.settings.bpm),
            !composition.settings.progression.isEmpty
        else {
            throw EnvoyMusicGenerator.GeneratorError.invalidConfiguration
        }
        var song = composition
        if let stem {
            for voice in Voice.allCases {
                var patch = song.patches[voice] ?? voice.patch
                patch.mute = voice != stem
                patch.solo = voice == stem
                song.patches[voice] = patch
            }
            guard
                EnvoyArrangement(song, rate: Double(rate)).events.contains(
                    where: { $0.voice == stem })
            else {
                throw ExportError.silentStem
            }
        }
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent(
                "Envoy-\(stem?.rawValue ?? "Mix")-\(song.seed)-\(UUID().uuidString.prefix(6))"
            )
            .appendingPathExtension(format.rawValue)
        var settings: [String: Any] = [
            AVSampleRateKey: Double(rate), AVNumberOfChannelsKey: 2,
        ]
        if format == .m4a {
            settings[AVFormatIDKey] = kAudioFormatMPEG4AAC
            settings[AVEncoderBitRateKey] = 256000
        } else {
            settings[AVFormatIDKey] = kAudioFormatLinearPCM
            settings[AVLinearPCMBitDepthKey] = bits
            settings[AVLinearPCMIsFloatKey] = bits == 32
            settings[AVLinearPCMIsBigEndianKey] = format == .aiff
            settings[AVLinearPCMIsNonInterleaved] = false
        }
        do {
            let file = try AVAudioFile(
                forWriting: url,
                settings: settings,
                commonFormat: .pcmFormatFloat32,
                interleaved: false
            )
            defer { if #available(iOS 18, *) { file.close() } }
            let capacity = AVAudioFrameCount(
                ceil(Double(rate) * 60 * Double(song.beats) / song.settings.bpm)
                    + 2
            )
            guard
                let block = AVAudioPCMBuffer(
                    pcmFormat: file.processingFormat,
                    frameCapacity: capacity
                ),
                let data = block.floatChannelData
            else { throw ExportError.buffer }
            var written = 0
            try EnvoyMusicGenerator.render(song, rate: Double(rate)) {
                l,
                r,
                total in
                try Task.checkCancellation()
                block.frameLength = AVAudioFrameCount(l.count)
                data[0].update(from: l, count: l.count)
                data[1].update(from: r, count: r.count)
                if !loop {
                    let fade = min(total / 4, rate * 2)
                    for i in min(
                        l.count,
                        max(0, total - fade - written)
                    )..<l.count {
                        let amount =
                            Float(total - written - i) / Float(max(1, fade))
                        data[0][i] *= amount
                        data[1][i] *= amount
                    }
                }
                try file.write(from: block)
                written += l.count
                progress(Double(written) / Double(total))
            }
            return url
        } catch {
            try? FileManager.default.removeItem(at: url)
            throw error
        }
    }

    enum ExportError: LocalizedError {
        case silentStem, buffer
        var errorDescription: String? {
            switch self {
            case .silentStem:
                "This instrument has no notes in the current arrangement."
            case .buffer: "Could not allocate the audio export buffer."
            }
        }
    }
}
