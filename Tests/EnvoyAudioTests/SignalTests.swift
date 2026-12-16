import Testing
import Foundation
import AVFoundation
@testable import EnvoyAudioCore

@Suite(.serialized) struct SignalTests {
    let mix = EnvoyAudioFusion(sources: [
        .init(look: .hellfire, weight: 40), .init(look: .divine, weight: 25),
        .init(look: .battle, weight: 35), .init(look: .ash, weight: -.infinity)
    ], seed: 42)

    @Test func fusion() throws {
        #expect(mix.normalized.count == 3)
        #expect(abs(mix.normalized.reduce(0) { $0 + $1.weight } - 1) < 1e-12)
        #expect(abs(mix.settings.bpm - 147.5) < 1e-9)
        #expect(EnvoyAudioFusion.random(seed: 27) == EnvoyAudioFusion.random(seed: 27))
        let song = EnvoyScore(fusion: mix, bars: 16, beats: 3)
        let arrangement = EnvoyArrangement(song, rate: 44100)
        #expect(Set(arrangement.sections).count == 8)
        #expect(arrangement.events.allSatisfy { $0.start >= 0 && Double($0.start) < 44100 * song.duration })
    }

    @Test func deterministicStereo() async throws {
        let song = EnvoyScore(fusion: .random(seed: 42), bars: 4)
        async let a = Task.detached { try EnvoyMusicGenerator.generate(score: song) }.value
        async let b = Task.detached { try EnvoyMusicGenerator.generate(score: song) }.value
        let (first, second) = try await (a, b)
        #expect(first.left == second.left && first.right == second.right)
        #expect(first.left != first.right)
        #expect(first.left.count == Int((song.duration * 44100).rounded()))
        for channel in [first.left, first.right] {
            #expect(channel.first == 0 && channel.last == 0)
            #expect(channel.allSatisfy { $0.isFinite && abs($0) <= 0.891 })
            #expect(channel.contains { abs($0) > 0.1 })
        }
        var other = song
        other.seed = 13
        let changed = try EnvoyMusicGenerator.generate(score: other)
        #expect(first.left != changed.left)
    }

    @Test func styles() throws {
        var fingerprints = Set<[Float]>()
        for look in EnvoyAudioLook.allCases {
            let buffer = try EnvoyMusicGenerator.generate(look: look, bars: 8)
            #expect(buffer.left.allSatisfy { $0.isFinite && abs($0) <= 0.891 })
            #expect(buffer.right.allSatisfy { $0.isFinite && abs($0) <= 0.891 })
            fingerprints.insert(Array(buffer.left.prefix(5000)))
        }
        #expect(fingerprints.count == 8)
    }

    @Test func exports() throws {
        let song = EnvoyScore(look: .battle, bars: 1)
        for format in EnvoyAudioExport.Format.allCases {
            for rate in [44100, 48000, 96000] where format != .m4a || rate <= 48000 {
                for bits in (format == .m4a ? [16] : [16, 24, 32]) {
                    let export = EnvoyAudioExport(format: format, rate: rate, bits: bits, stem: .impact)
                    let url = try export.write(song)
                    defer { try? FileManager.default.removeItem(at: url) }
                    let file = try AVAudioFile(forReading: url)
                    #expect(file.fileFormat.channelCount == 2)
                    #expect(file.fileFormat.sampleRate == Double(rate))
                    if format != .m4a {
                        #expect(file.fileFormat.streamDescription.pointee.mBitsPerChannel == UInt32(bits))
                    }
                    #expect(abs(Double(file.length) - song.duration * Double(rate)) < 2049)
                    let block = try #require(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: 4096))
                    try file.read(into: block)
                    let data = try #require(block.floatChannelData)
                    #expect((0..<Int(block.frameLength)).contains { abs(data[0][$0]) > 0.01 })
                }
            }
        }
    }

    @Test func stemAndMixer() throws {
        var song = EnvoyScore(bars: 8)
        song.steps[.kick] = 0x1111
        let full = EnvoyArrangement(song, rate: 44100)
        let kicks = full.events.filter { $0.voice == .kick }
        #expect(kicks.count == 32)
        var patch = Voice.kick.patch
        patch.solo = true
        song.patches[.kick] = patch
        let solo = EnvoyArrangement(song, rate: 44100)
        #expect(solo.events.map(\.start) == kicks.map(\.start))
        patch.mute = true
        song.patches[.kick] = patch
        #expect(EnvoyArrangement(song, rate: 44100).events.isEmpty)
    }

    @Test func matchingPreviewAndExport() throws {
        let song = EnvoyScore(look: .divine, bars: 2)
        let url = try EnvoyAudioExport(format: .wav, bits: 32).write(song)
        defer { try? FileManager.default.removeItem(at: url) }
        let file = try AVAudioFile(forReading: url)
        let block = try #require(AVAudioPCMBuffer(pcmFormat: file.processingFormat, frameCapacity: UInt32(file.length)))
        try file.read(into: block)
        let clip = try EnvoyClip(song, rate: 44100)
        let saved = try #require(block.floatChannelData)
        let live = try #require(clip.buffer.floatChannelData)
        #expect(block.frameLength == clip.buffer.frameLength)
        for ch in 0..<2 {
            #expect((0..<Int(block.frameLength)).allSatisfy { saved[ch][$0] == live[ch][$0] })
        }
    }

    @Test func cancellation() async {
        let task = Task.detached { try EnvoyMusicGenerator.generate(look: .ash, bars: 64) }
        task.cancel()
        do {
            _ = try await task.value
            Issue.record("Render ignored cancellation")
        } catch {
            #expect(error is CancellationError)
        }
    }

    @Test func renderBudget() throws {
        let start = Date()
        let clip = try EnvoyClip(EnvoyScore(), rate: 44100)
        let elapsed = Date().timeIntervalSince(start)
        print("16 bars, 44.1 kHz:", elapsed, "s, cached bytes:", clip.bytes)
        #expect(clip.bytes < 64 * 1024 * 1024)
        #expect(clip.readings.contains { $0.spectrum.contains { $0 > 0.1 } })
    }
}
