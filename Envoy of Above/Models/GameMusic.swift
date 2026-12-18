//
//  GameMusic.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 12.12.26.
//

import AVFAudio
import CryptoKit
import Foundation
import OSLog
import Observation

@MainActor
@Observable
final class GameMusic {
    private(set) var isEnabled: Bool
    private(set) var volume: Double
    private(set) var isPlaying = false
    private(set) var title = ""
    private(set) var waveform: [Double] = []
    private(set) var loadFailed = false
    private(set) var duration: TimeInterval = 0
    private(set) var tracks: [String] = []
    private(set) var selectedIndex = 0
    private(set) var isLoading = false
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let playback = MusicPlayback()
    @ObservationIgnored private var active = true
    @ObservationIgnored private var wantsPlayback: Bool
    @ObservationIgnored private var restartPending = false
    @ObservationIgnored private var revision = 0
    @ObservationIgnored private var syncTask: Task<Void, Never>?
    private var positionAtUpdate: TimeInterval = 0
    private var updateTime = ContinuousClock.now
    var position: TimeInterval {
        guard isPlaying, duration > 0 else { return positionAtUpdate }
        let elapsed = updateTime.duration(to: .now).components
        let seconds =
            Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18
        return (positionAtUpdate + seconds).truncatingRemainder(
            dividingBy: duration
        )
    }
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        isEnabled =
            defaults.object(forKey: "musicEnabled") as? Bool
            ?? defaults.object(forKey: "menuMusicEnabled") as? Bool
            ?? true
        wantsPlayback =
            defaults.object(forKey: "musicWantsPlayback") == nil
            || defaults.bool(forKey: "musicWantsPlayback")
        let savedVolume =
            defaults.object(forKey: "musicVolume") as? Double
            ?? defaults.object(forKey: "menuMusicVolume") as? Double
            ?? 0.4
        volume = min(1, max(0, savedVolume))
    }
    func prepare() async {
        guard !isLoading, duration == 0 else { return }
        isLoading = true
        defer {
            isLoading = false
            schedulePlaybackUpdate()
        }
        loadFailed = false
        do {
            tracks = try MusicSynth.titles()
            let saved = defaults.integer(forKey: "musicTrackIndex")
            selectedIndex = tracks.indices.contains(saved) ? saved : 0
            let track = try await playback.prepare(index: selectedIndex)
            try Task.checkCancellation()
            title = track.title
            waveform = track.waveform
            duration = track.duration
        } catch is CancellationError {
            // A later appearance can prepare the track again.
        } catch {
            loadFailed = true
            Self.logger.error(
                "Music preparation failed: \(error.localizedDescription, privacy: .public)"
            )
        }
    }
    func selectTrack(_ index: Int, temporary: Bool = false) async {
        guard !isLoading, tracks.indices.contains(index),
            index != selectedIndex || loadFailed
        else { return }
        isLoading = true
        revision += 1
        defer {
            isLoading = false
            schedulePlaybackUpdate()
        }
        await syncTask?.value
        do {
            let track = try await playback.prepare(index: index)
            selectedIndex = index
            if !temporary { defaults.set(index, forKey: "musicTrackIndex") }
            title = track.title
            waveform = track.waveform
            duration = track.duration
            loadFailed = false
            restartPending = false
            updatePosition(0, playing: false)
        } catch {
            loadFailed = true
            Self.logger.error(
                "Track change failed: \(error.localizedDescription, privacy: .public)"
            )
        }
    }
    func chime(_ pitch: Double) {
        guard shouldPlay, volume > 0 else { return }
        let gain = Float(volume) * 0.44
        Task { await playback.chime(pitch, gain: gain) }
    }

    func nextTrack() async {
        guard !tracks.isEmpty else { return }
        await selectTrack((selectedIndex + 1) % tracks.count)
    }
    func previousTrack() async {
        guard !tracks.isEmpty else { return }
        await selectTrack((selectedIndex + tracks.count - 1) % tracks.count)
    }
    func setEnabled(_ enabled: Bool) {
        isEnabled = enabled
        if enabled {
            wantsPlayback = true
            defaults.set(true, forKey: "musicWantsPlayback")
        }
        defaults.set(enabled, forKey: "musicEnabled")
        schedulePlaybackUpdate()
    }
    func setVolume(_ value: Double) {
        volume = min(1, max(0, value))
        defaults.set(volume, forKey: "musicVolume")
        schedulePlaybackUpdate()
    }
    func togglePlayback() {
        if !isEnabled {
            setEnabled(true)
        } else {
            wantsPlayback.toggle()
            defaults.set(wantsPlayback, forKey: "musicWantsPlayback")
            schedulePlaybackUpdate()
        }
    }
    func restart() {
        restartPending = true
        updatePosition(0, playing: isPlaying)
        schedulePlaybackUpdate()
    }
    func setActive(_ active: Bool) {
        guard self.active != active else { return }
        self.active = active
        schedulePlaybackUpdate()
    }
    private var shouldPlay: Bool { active && isEnabled && wantsPlayback }
    private func schedulePlaybackUpdate() {
        if !shouldPlay, isPlaying { updatePosition(position, playing: false) }
        revision += 1
        guard !isLoading, duration > 0, syncTask == nil else { return }
        // A single reconciler lets AVAudioSession finish each transition.
        // Changes made during an await are picked up before committing playback.
        syncTask = Task { await reconcilePlayback() }
    }
    private func reconcilePlayback() async {
        defer { syncTask = nil }
        while !Task.isCancelled, !isLoading {
            let current = revision
            let play = shouldPlay
            let releaseSession = !active || !isEnabled
            let restart = restartPending
            restartPending = false
            let pausedPosition = await playback.apply(
                volume: Float(volume),
                restart: restart,
                pause: !play
            )
            guard current == revision else { continue }
            do {
                if play {
                    try await playback.activate()
                    guard current == revision, !Task.isCancelled else {
                        continue
                    }
                    let startedAt = try await playback.play()
                    guard current == revision else { continue }
                    updatePosition(startedAt, playing: true)
                } else {
                    updatePosition(pausedPosition, playing: false)
                    // Retain the active session during a manual pause in the foreground.
                    if releaseSession {
                        try await playback.deactivate()
                    }
                }
            } catch {
                Self.logger.error(
                    "Music playback update failed: \(error.localizedDescription, privacy: .public)"
                )
                guard current == revision else { continue }
                if play {
                    wantsPlayback = false
                    updatePosition(pausedPosition, playing: false)
                }
            }
            if current == revision { return }
        }
    }
    private func updatePosition(_ time: TimeInterval, playing: Bool) {
        positionAtUpdate = time
        updateTime = .now
        isPlaying = playing
    }
    private static let logger = Logger(
        subsystem: Bundle.main.bundleIdentifier ?? "EnvoyOfAbove",
        category: "Music"
    )
}
private actor MusicPlayback {
    struct Metadata: Sendable {
        let title: String
        let waveform: [Double]
        let duration: TimeInterval
    }
    private enum PlaybackError: Error {
        case activationFailed, deactivationFailed, playbackFailed
    }
    private var player: AVAudioPlayer?
    private var fading: AVAudioPlayer?
    private var effects: [Int: AVAudioPlayer] = [:]
    private var cacheKey: String?
    private var categoryConfigured = false

    func chime(_ pitch: Double, gain: Float) {
        guard sessionActive, (60...3000).contains(pitch) else { return }
        let key = Int(pitch.rounded())
        if effects[key] == nil {
            if effects.count >= 32,
                let unused = effects.first(where: { !$0.value.isPlaying })?.key
            {
                effects[unused] = nil
            }
            guard effects.count < 32 else { return }
            effects[key] = try? AVAudioPlayer(
                data: MusicSynth.chime(Double(key))
            )
        }
        guard let effect = effects[key] else { return }
        effect.volume = gain
        effect.currentTime = 0
        effect.play()
    }
    private var sessionActive = false
    // Cache only rendered PCM and its display metadata. Score edits invalidate the key.
    private func cachedTrack(_ index: Int) throws -> MusicSynth.Track {
        if cacheKey == nil {
            cacheKey = SHA256.hash(data: try GameJSON.music.data()).map {
                String(format: "%02x", $0)
            }.joined()
        }
        guard let digest = cacheKey else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let folder = URL.cachesDirectory.appending(path: "EnvoyMusic-v1")
        let file = folder.appending(path: "\(digest)-\(index).plist")
        if let data = try? Data(contentsOf: file),
            let track = try? PropertyListDecoder().decode(
                MusicSynth.Track.self,
                from: data
            ),
            track.waveform.count == 40, track.audio.starts(with: "RIFF".utf8),
            (try? AVAudioPlayer(data: track.audio)) != nil
        {
            return track
        }
        let track = try MusicSynth.renderBundledTrack(index: index)
        try? FileManager.default.createDirectory(
            at: folder,
            withIntermediateDirectories: true
        )
        try? PropertyListEncoder().encode(track).write(
            to: file,
            options: .atomic
        )
        return track
    }

    func prepare(index: Int) throws -> Metadata {
        try Task.checkCancellation()
        let track = try cachedTrack(index)
        try Task.checkCancellation()
        let audio = try AVAudioPlayer(data: track.audio)
        audio.numberOfLoops = -1
        let info = Metadata(
            title: track.title,
            waveform: track.waveform,
            duration: audio.duration
        )
        audio.prepareToPlay()
        fading?.stop()
        fading = player?.isPlaying == true ? player : nil
        player = audio
        return info
    }
    func apply(volume: Float, restart: Bool, pause: Bool) -> TimeInterval {
        guard let player else { return 0 }
        if pause {
            player.pause()
            fading?.stop()
            fading = nil
            for effect in effects.values { effect.stop() }
        }
        if let prior = fading, !pause {
            player.volume = 0
            if player.play() {
                player.setVolume(volume, fadeDuration: 0.42)
                prior.setVolume(0, fadeDuration: 0.42)
                Task {
                    try? await Task.sleep(for: .milliseconds(460))
                    if fading === prior {
                        prior.stop()
                        fading = nil
                    }
                }
            }
        } else {
            player.volume = volume
        }
        if restart { player.currentTime = 0 }
        return player.currentTime
    }
    func activate() async throws {
        guard !sessionActive else { return }
        #if os(iOS)
            let session = AVAudioSession.sharedInstance()
            if !categoryConfigured {
                try session.setCategory(.ambient)
                categoryConfigured = true
            }
            if #available(iOS 27.0, *) {
                guard try await session.activate(options: []) else {
                    throw PlaybackError.activationFailed
                }
            } else {
                try session.setActive(true)
            }
        #endif
        sessionActive = true
    }
    func play() throws -> TimeInterval {
        guard let player, player.isPlaying || player.play() else {
            throw PlaybackError.playbackFailed
        }
        return player.currentTime
    }
    func deactivate() async throws {
        guard sessionActive else { return }
        #if os(iOS)
            let session = AVAudioSession.sharedInstance()
            if #available(iOS 27.0, *) {
                guard try await session.deactivate(options: []) else {
                    throw PlaybackError.deactivationFailed
                }
            } else {
                try session.setActive(false)
            }
        #endif
        sessionActive = false
    }
}
nonisolated enum MusicSynth {
    private struct Score: Decodable {
        struct Mix: Decodable {
            let lead: Double
            let bass: Double
            let pad: Double
            let pulse: Double
        }
        let title: String
        let bpm: Double
        let melody: [Int?]
        let bass: [Int]
        let chords: [[Int]]
        let mix: Mix
        var valid: Bool {
            !title.isEmpty && (50...180).contains(bpm) && !bass.isEmpty
                && bass.count <= 32 && melody.count == bass.count * 4
                && chords.count * 2 == bass.count
                && chords.allSatisfy { (1...4).contains($0.count) }
                && (melody.compactMap { $0 } + bass + chords.flatMap { $0 })
                    .allSatisfy { (24...96).contains($0) }
                && [mix.lead, mix.bass, mix.pad, mix.pulse].allSatisfy {
                    (0...1).contains($0)
                }
        }
    }
    struct Track: Sendable, Codable {
        let title: String
        let audio: Data
        let waveform: [Double]
    }
    private enum Voice { case lead, bass, pad, pulse }
    private static let sampleRate = 22_050
    private static let library = Result { try loadScores(bundle: .main) }

    private static func scores(bundle: Bundle) throws -> [Score] {
        if bundle == .main { return try library.get() }
        return try loadScores(bundle: bundle)
    }

    private static func loadScores(bundle: Bundle) throws -> [Score] {
        let scores = try GameJSON.music.decode([Score].self, bundle: bundle)
        guard !scores.isEmpty, scores.allSatisfy(\.valid) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return scores
    }
    static func titles(bundle: Bundle = .main) throws -> [String] {
        try scores(bundle: bundle).map(\.title)
    }
    static func renderBundledTrack(index: Int = 0, bundle: Bundle = .main)
        throws -> Track
    {
        let library = try scores(bundle: bundle)
        guard library.indices.contains(index) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        let score = library[index]
        let eighth = 30 / score.bpm
        var samples = [Double](
            repeating: 0,
            count: Int(
                (Double(score.melody.count) * eighth * Double(sampleRate))
                    .rounded()
            )
        )
        for (index, note) in score.melody.enumerated() {
            if let note {
                add(
                    note,
                    at: Double(index) * eighth,
                    duration: eighth * 0.92,
                    gain: score.mix.lead,
                    voice: .lead,
                    to: &samples
                )
            }
        }
        for (index, note) in score.bass.enumerated() {
            let start = Double(index) * eighth * 4
            add(
                note,
                at: start,
                duration: eighth * 3.6,
                gain: score.mix.bass,
                voice: .bass,
                to: &samples
            )
            add(
                33,
                at: start,
                duration: 0.18,
                gain: score.mix.pulse,
                voice: .pulse,
                to: &samples
            )
        }
        for (index, chord) in score.chords.enumerated() {
            for note in chord {
                add(
                    note,
                    at: Double(index) * eighth * 8,
                    duration: eighth * 7.92,
                    gain: score.mix.pad / Double(chord.count),
                    voice: .pad,
                    to: &samples
                )
            }
        }
        let peak = samples.reduce(0.0) { max($0, abs($1)) }
        let gain = peak > 0 ? 0.78 / peak : 0
        let bars: [Double] = (0..<40).map { index in
            let start = index * samples.count / 40
            let end = (index + 1) * samples.count / 40
            let span: Range<Int> = start..<end
            return samples[span].reduce(0.0) {
                max($0, abs($1) * gain)
            }
        }
        return Track(
            title: score.title,
            audio: wav(samples, gain: gain),
            waveform: bars
        )
    }
    private static func add(
        _ note: Int,
        at start: Double,
        duration: Double,
        gain: Double,
        voice: Voice,
        to samples: inout [Double]
    ) {
        let offset = Int((start * Double(sampleRate)).rounded())
        let length = min(
            samples.count - offset,
            Int(duration * Double(sampleRate))
        )
        guard length > 0 else { return }
        let angularFrequency =
            2 * Double.pi * 440 * pow(2, Double(note - 69) / 12)
        let attack = voice == .pad ? 0.16 : 0.012
        let release = voice == .pad ? 0.28 : 0.085
        for index in 0..<length {
            let time = Double(index) / Double(sampleRate)
            let phase = angularFrequency * time
            let envelope = max(
                0,
                min(1, time / attack, (duration - time) / release)
            )
            let signal: Double
            switch voice {
            case .lead:
                signal =
                    (sin(phase) + 0.28 * sin(phase * 2) + 0.12 * sin(phase * 3))
                    * exp(-4 * time)
            case .bass:
                signal = sin(phase) + 0.16 * sin(phase * 2)
            case .pad:
                signal = 0.65 * sin(phase) + 0.35 * sin(phase * 1.004)
            case .pulse:
                signal =
                    sin(phase + 2.5 * (1 - exp(-35 * time))) * exp(-22 * time)
            }
            samples[offset + index] += signal * envelope * gain
        }
    }
    static func chime(_ pitch: Double) -> Data {
        let samples: [Double] = (0..<(sampleRate / 3)).map { frame in
            let time = Double(frame) / Double(sampleRate)
            let phase = time * pitch * 2 * Double.pi
            let wave =
                sin(phase) + 0.32 * sin(phase * 2.01) + 0.14 * sin(phase * 3.97)
            return wave * min(1, time * 220) * exp(-time * 17)
        }
        return wav(samples, gain: 0.58)
    }

    private static func wav(_ samples: [Double], gain: Double) -> Data {
        let bytes = UInt32(samples.count * MemoryLayout<Int16>.size)
        var data = Data()
        data.reserveCapacity(Int(bytes) + 44)
        func append<T: FixedWidthInteger>(_ value: T) {
            var littleEndian = value.littleEndian
            withUnsafeBytes(of: &littleEndian) { data.append(contentsOf: $0) }
        }
        data.append(contentsOf: "RIFF".utf8)
        append(bytes + 36)
        data.append(contentsOf: "WAVEfmt ".utf8)
        append(UInt32(16))
        append(UInt16(1))
        append(UInt16(1))
        append(UInt32(sampleRate))
        append(UInt32(sampleRate * 2))
        append(UInt16(2))
        append(UInt16(16))
        data.append(contentsOf: "data".utf8)
        append(bytes)
        for sample in samples {
            append(Int16((sample * gain * Double(Int16.max)).rounded()))
        }
        return data
    }
}
