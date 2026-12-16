//
//  EnvoyAnalysis.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import AVFoundation
import Accelerate

nonisolated struct AudioReading: Sendable {
    var waveform: [Float] = []
    var spectrum: [Float] = []
    var rms = StereoFrame.zero
    var peak = StereoFrame.zero
}

// Published only after rendering and analysis. Playback treats this PCM as immutable.
nonisolated final class EnvoyClip: @unchecked Sendable {
    let buffer: AVAudioPCMBuffer
    let readings: [AudioReading]
    let sections: [Int]
    let bytes: Int

    init(
        restored buffer: AVAudioPCMBuffer,
        readings: [AudioReading],
        sections: [Int]
    ) {
        self.buffer = buffer
        self.readings = readings
        self.sections = sections
        bytes =
            Int(buffer.frameLength) * 8 + readings.count * (128 + 32 + 16) * 4
    }

    init(_ song: EnvoyScore, rate: Double) throws {
        guard song.duration.isFinite, song.duration > 0, song.duration <= 240,
            let format = AVAudioFormat(
                standardFormatWithSampleRate: rate,
                channels: 2
            ),
            let pcm = AVAudioPCMBuffer(
                pcmFormat: format,
                frameCapacity: UInt32((song.duration * rate).rounded())
            ),
            let data = pcm.floatChannelData
        else { throw EnvoyMusicGenerator.GeneratorError.invalidConfiguration }
        var cursor = 0
        try EnvoyMusicGenerator.render(song, rate: rate) { left, right, total in
            guard total == Int(pcm.frameCapacity), cursor + left.count <= total
            else {
                throw EnvoyMusicGenerator.GeneratorError.invalidConfiguration
            }
            data[0].advanced(by: cursor).update(from: left, count: left.count)
            data[1].advanced(by: cursor).update(from: right, count: right.count)
            cursor += left.count
        }
        pcm.frameLength = UInt32(cursor)
        buffer = pcm
        sections = EnvoyArrangement(song, rate: rate).sections
        readings = try Self.analyze(
            data[0],
            data[1],
            frames: cursor,
            rate: rate
        )
        bytes = cursor * 8 + readings.count * (128 + 32 + 16) * 4
    }

    private static func analyze(
        _ l: UnsafePointer<Float>,
        _ r: UnsafePointer<Float>,
        frames: Int,
        rate: Double
    ) throws -> [AudioReading] {
        let n = 2048
        guard
            let transform = vDSP_DFT_zop_CreateSetup(
                nil,
                vDSP_Length(n),
                .FORWARD
            )
        else {
            throw EnvoyMusicGenerator.GeneratorError.invalidConfiguration
        }
        defer { vDSP_DFT_DestroySetup(transform) }
        var window = [Float](repeating: 0, count: n)
        vDSP_hann_window(&window, vDSP_Length(n), Int32(vDSP_HANN_NORM))
        let zeros = [Float](repeating: 0, count: n)
        var real = zeros
        var imag = zeros
        var input = zeros
        var results: [AudioReading] = []
        let hop = Int(rate / 20)
        for start in stride(from: 0, to: frames, by: hop) {
            try Task.checkCancellation()
            var reading = AudioReading()
            let count = vDSP_Length(min(hop, frames - start))
            for (index, channel) in [l, r].enumerated() {
                vDSP_rmsqv(channel + start, 1, &reading.rms[index], count)
                vDSP_maxmgv(channel + start, 1, &reading.peak[index], count)
            }
            for i in 0..<n {
                input[i] =
                    start + i < frames ? (l[start + i] + r[start + i]) * 0.5 : 0
                if i % 16 == 0 { reading.waveform.append(input[i]) }
                input[i] *= window[i]
            }
            vDSP_DFT_Execute(transform, input, zeros, &real, &imag)
            var lo = 1
            for band in 1...32 {
                let hi = min(
                    n / 2,
                    max(lo + 1, Int(pow(900.0, Double(band) / 32)))
                )
                var magnitude: Float = 0
                for bin in lo..<hi {
                    magnitude = max(magnitude, hypotf(real[bin], imag[bin]))
                }
                reading.spectrum.append(
                    min(
                        1,
                        max(0, 1 + log10f(max(0.00001, magnitude / 512)) / 3.5)
                    )
                )
                lo = hi
            }
            results.append(reading)
        }
        return results
    }
}
