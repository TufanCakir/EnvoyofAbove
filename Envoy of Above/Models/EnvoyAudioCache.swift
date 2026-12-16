//
//  EnvoyAudioCache.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import AVFoundation
import CryptoKit
import Foundation
import OSLog

// The actor serializes atomic replacement, recency updates and eviction.
actor EnvoyAudioCache {
    nonisolated struct Stats: Sendable {
        var bytes = 0
        var tracks = 0
    }

    private let directory: URL?
    private var folder: URL {
        directory
            ?? URL.cachesDirectory.appending(
                path: "EnvoyAudio",
                directoryHint: .isDirectory
            )
    }
    private let files = FileManager.default
    private var limit: Int
    private var generation = 0

    init(directory: URL? = nil, limit: Int = 256 * 1_048_576) {
        self.directory = directory
        self.limit = max(0, limit)
    }

    private func url(_ key: String) -> URL {
        folder.appendingPathComponent(key).appendingPathExtension("eoaudio")
    }

    func lookup(_ song: EnvoyScore, rate: Double) throws -> (
        String?, EnvoyClip?
    ) {
        try Task.checkCancellation()
        guard let key = try? EnvoyAudioCacheKey(song, rate: rate).digest()
        else { return (nil, nil) }
        let file = url(key)
        let layout = Layout(key: key, song: song, rate: rate)
        guard let attributes = try? files.attributesOfItem(atPath: file.path)
        else { return (key, nil) }
        do {
            guard attributes[.size] as? Int == layout.size else {
                throw CocoaError(.fileReadCorruptFile)
            }
            let data = try Data(contentsOf: file, options: .mappedIfSafe)
            try Task.checkCancellation()
            let clip = try layout.decode(data)
            try Task.checkCancellation()
            try? files.setAttributes(
                [.modificationDate: Date()],
                ofItemAtPath: file.path
            )
            return (key, clip)
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            if (error as? CocoaError)?.code == .fileReadCorruptFile {
                try? files.removeItem(at: file)
            }
            AudioTiming.log.warning(
                "Disk cache miss: \(error.localizedDescription)"
            )
            return (key, nil)
        }
    }

    func store(
        _ clip: EnvoyClip,
        key: String,
        song: EnvoyScore,
        rate: Double,
        generation: Int
    ) throws {
        guard generation == self.generation else { return }
        let layout = Layout(key: key, song: song, rate: rate)
        guard layout.size <= limit else { return }
        try Task.checkCancellation()
        let data = try layout.encode(clip)
        try Task.checkCancellation()
        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        try data.write(to: url(key), options: .atomic)
        _ = try prune()
    }

    func clear(generation: Int) throws {
        guard generation >= self.generation else { return }
        self.generation = generation
        if files.fileExists(atPath: folder.path) {
            try files.removeItem(at: folder)
        }
    }

    func prune(limit newLimit: Int? = nil) throws -> Stats {
        if let newLimit { limit = max(0, newLimit) }
        guard files.fileExists(atPath: folder.path) else { return Stats() }
        let keys: Set<URLResourceKey> = [
            .contentModificationDateKey, .fileSizeKey,
        ]
        let urls = try files.contentsOfDirectory(
            at: folder,
            includingPropertiesForKeys: Array(keys)
        )
        var items: [(file: URL, bytes: Int, date: Date)] = []
        var stats = Stats()
        for file in urls where file.pathExtension == "eoaudio" {
            let values = try file.resourceValues(forKeys: keys)
            let bytes = values.fileSize ?? 0
            items.append(
                (file, bytes, values.contentModificationDate ?? .distantPast)
            )
            stats.bytes += bytes
            stats.tracks += 1
        }
        for item in items.sorted(by: { $0.date < $1.date }) {
            guard stats.bytes > limit else { break }
            try files.removeItem(at: item.file)
            stats.bytes -= item.bytes
            stats.tracks -= 1
        }
        return stats
    }

    // V1: expected ASCII header, one section byte per bar, 164 Float32 values
    // per reading, planar Float32 stereo, then SHA-256 over all preceding bytes.
    // Derive every length from the request, never from untrusted file contents.
    private nonisolated struct Layout {
        let header: Data
        let rate: Double
        let frames: Int
        let bars: Int
        let count: Int
        var size: Int {
            header.count + bars + count * 164 * 4 + frames * 8 + 32
        }

        init(key: String, song: EnvoyScore, rate: Double) {
            self.rate = rate
            frames = Int((song.duration * rate).rounded())
            bars = song.bars
            let hop = Int(rate / 20)
            count = (frames + hop - 1) / hop
            header = Data(
                "EOA1 F32LE 2 \(key) \(rate) \(frames) \(bars) \(count)\n".utf8
            )
        }

        func encode(_ clip: EnvoyClip) throws -> Data {
            guard let channels = clip.buffer.floatChannelData,
                Int(clip.buffer.frameLength) == frames,
                clip.readings.count == count, clip.sections.count == bars
            else {
                throw CocoaError(.fileWriteUnknown)
            }
            var data = header
            data.reserveCapacity(size)
            data.append(contentsOf: clip.sections.map { UInt8($0) })
            for reading in clip.readings {
                reading.waveform.withUnsafeBytes { data.append(contentsOf: $0) }
                reading.spectrum.withUnsafeBytes { data.append(contentsOf: $0) }
                withUnsafeBytes(of: reading.rms) { data.append(contentsOf: $0) }
                withUnsafeBytes(of: reading.peak) {
                    data.append(contentsOf: $0)
                }
            }
            for channel in 0..<2 {
                data.append(
                    UnsafeRawPointer(channels[channel]).assumingMemoryBound(
                        to: UInt8.self
                    ),
                    count: frames * 4
                )
            }
            data.append(contentsOf: SHA256.hash(data: data))
            guard data.count == size else {
                throw CocoaError(.fileWriteUnknown)
            }
            return data
        }

        func decode(_ data: Data) throws -> EnvoyClip {
            guard data.count == size, data.starts(with: header),
                SHA256.hash(data: data.dropLast(32)).elementsEqual(
                    data.suffix(32)
                ),
                let format = AVAudioFormat(
                    standardFormatWithSampleRate: rate,
                    channels: 2
                ),
                let pcm = AVAudioPCMBuffer(
                    pcmFormat: format,
                    frameCapacity: UInt32(frames)
                ),
                let channels = pcm.floatChannelData
            else { throw CocoaError(.fileReadCorruptFile) }
            let sections = data.dropFirst(header.count).prefix(bars).map(
                Int.init
            )
            guard sections.allSatisfy(EnvoyArrangement.names.indices.contains)
            else {
                throw CocoaError(.fileReadCorruptFile)
            }
            var readings: [AudioReading] = []
            readings.reserveCapacity(count)
            try data.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) in
                var offset = header.count + bars
                func copy(_ destination: UnsafeMutableRawBufferPointer) {
                    let end = offset + destination.count
                    destination.copyMemory(
                        from: UnsafeRawBufferPointer(
                            rebasing: bytes[offset..<end]
                        )
                    )
                    offset = end
                }
                for _ in 0..<count {
                    try Task.checkCancellation()
                    var reading = AudioReading(
                        waveform: Array(repeating: 0, count: 128),
                        spectrum: Array(repeating: 0, count: 32)
                    )
                    reading.waveform.withUnsafeMutableBytes(copy)
                    reading.spectrum.withUnsafeMutableBytes(copy)
                    withUnsafeMutableBytes(of: &reading.rms, copy)
                    withUnsafeMutableBytes(of: &reading.peak, copy)
                    readings.append(reading)
                }
                for channel in 0..<2 {
                    copy(
                        UnsafeMutableRawBufferPointer(
                            start: channels[channel],
                            count: frames * 4
                        )
                    )
                }
            }
            pcm.frameLength = UInt32(frames)
            return EnvoyClip(
                restored: pcm,
                readings: readings,
                sections: sections
            )
        }
    }
}
