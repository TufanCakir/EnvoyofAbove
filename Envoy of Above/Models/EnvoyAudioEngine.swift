//
//  EnvoyAudioEngine.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import AVFoundation
import Foundation
import OSLog
import Observation

@MainActor
@Observable
final class EnvoyAudioEngine {

    static let shared = EnvoyAudioEngine()

    // MARK: - Playback State

    enum PlaybackState: String, Sendable {

        case idle
        case rendering
        case playing
        case paused
        case failed
    }

    private(set) var state: PlaybackState = .idle

    var isPlaying: Bool {
        state == .playing
    }

    var isRendering: Bool {
        state == .rendering
    }

    var isPaused: Bool {
        state == .paused
    }

    // MARK: - Track Information

    private(set) var currentLook: EnvoyAudioLook = .hellfire

    private(set) var currentFusion: EnvoyAudioFusion?

    private(set) var currentSeed: UInt64 = 42

    private(set) var duration: Double = 0

    private(set) var errorMessage: String?

    enum CacheSource: String {
        case memory = "Memory"
        case disk = "Disk"
        case generated = "Generated"
    }

    private(set) var cacheSource: CacheSource?
    private(set) var diskStats = EnvoyAudioCache.Stats()
    private(set) var cacheError: String?
    private let disk = EnvoyAudioCache()
    private var diskGeneration = 0
    private var memoryGeneration = 0
    private var diskMaintenance: Task<Void, Never>?
    private var requestStart = ContinuousClock.now
    private(set) var timings: [String: Double] = [:]
    private(set) var diskLimitMB = 256
    private var preparedGraphMS: Double?

    var currentTrackName: String {

        currentFusion?.name ?? currentLook.rawValue
    }

    var currentBPM: Double { score.settings.bpm }
    private(set) var score = EnvoyScore()
    private(set) var isPreparing = false
    private(set) var volume: Float = 0.5
    private(set) var loopEnabled = true
    var reverbAmount: Float { Float(score.master.reverb * 100) }
    var songBars: Int { score.bars }
    private let sampleRate = 44100.0
    private let engine = AVAudioEngine()
    private var player = AVAudioPlayerNode()
    private var standby = AVAudioPlayerNode()
    private var pitch = AVAudioUnitTimePitch()
    private var nextPitch = AVAudioUnitTimePitch()
    private var configured = false
    private var clip: EnvoyClip?
    var sectionMarkers: [Double] {
        guard let sections = clip?.sections, !sections.isEmpty else {
            return []
        }
        return sections.indices.compactMap { i in
            guard i > 0, sections[i] != sections[i - 1] else { return nil }
            return Double(i) / Double(sections.count)
        }
    }
    private var renderTask: Task<Void, Never>?
    private var fadeTask: Task<Void, Never>?
    private var crossfade: Task<Void, Never>?
    private var requestID = UUID()
    private var playbackID = UUID()
    private var interrupted = false
    private var suspended = true
    private var studioActive = false
    private var backgroundScore: EnvoyScore?
    private var backgroundVolume: Float = 0.5
    private var automaticResumeBlocked = false
    private var pendingLoop = true
    private var deferred: (score: EnvoyScore, loop: Bool)?
    private var resumePending = false
    private var pendingScore: EnvoyScore?
    private var queuedGameScore: EnvoyScore?
    private var cache: [(score: EnvoyScore, clip: EnvoyClip)] = []
    private(set) var cacheBytes = 0
    private let cacheLimit = 64 * 1024 * 1024
    var cachedTracks: Int { cache.count }
    var cacheSizeMB: Double { Double(cacheBytes) / 1_048_576 }

    var reading: AudioReading {
        guard let clip, !clip.readings.isEmpty else { return AudioReading() }
        return clip.readings[
            min(clip.readings.count - 1, Int(currentTime * 20))
        ]
    }

    var section: String {
        guard let clip, !clip.sections.isEmpty else { return "" }
        let bar = min(clip.sections.count - 1, Int(progress * Double(songBars)))
        return EnvoyArrangement.names[clip.sections[bar]]
    }

    private init() {
        let center = NotificationCenter.default
        for name in [
            AVAudioSession.interruptionNotification,
            AVAudioSession.routeChangeNotification,
            Notification.Name.AVAudioEngineConfigurationChange,
        ] {
            center.addObserver(forName: name, object: nil, queue: .main) {
                [weak self] notification in
                let type =
                    notification.userInfo?[AVAudioSessionInterruptionTypeKey]
                    as? UInt
                let options =
                    notification.userInfo?[AVAudioSessionInterruptionOptionKey]
                    as? UInt ?? 0
                let reason =
                    notification.userInfo?[AVAudioSessionRouteChangeReasonKey]
                    as? UInt
                Task { @MainActor [weak self] in
                    self?.handle(
                        name,
                        type: type,
                        options: options,
                        reason: reason
                    )
                }
            }
        }
    }

    private func handle(
        _ name: Notification.Name,
        type: UInt?,
        options: UInt,
        reason: UInt?
    ) {
        switch name {
        case AVAudioSession.interruptionNotification:
            guard let type,
                let event = AVAudioSession.InterruptionType(rawValue: type)
            else { return }
            switch event {
            case .began:
                interrupted = true
                suspendPlayback()
            case .ended:
                interrupted = false
                if !AVAudioSession.InterruptionOptions(rawValue: options)
                    .contains(.shouldResume)
                {
                    blockAutomaticResume()
                }
                restorePlayback()
            @unknown default:
                break
            }
        case AVAudioSession.routeChangeNotification:
            if reason
                == AVAudioSession.RouteChangeReason.oldDeviceUnavailable
                .rawValue
            {
                suspendPlayback()
                blockAutomaticResume()
            }
        default:
            if isPlaying && !isPreparing && !engine.isRunning && !suspended
                && !interrupted
            {
                restart()
            }
        }
    }

    // MARK: - Playback ownership

    func setBackgroundMusic(enabled: Bool, volume: Float, look: EnvoyAudioLook)
    {
        var song = EnvoyScore(look: look, seed: 42, bars: 16)
        song.master.reverb = 0.12
        if enabled && backgroundScore == nil { automaticResumeBlocked = false }
        backgroundScore = enabled ? song : nil
        backgroundVolume = volume.isFinite ? min(1, max(0, volume)) : 0.5
        syncBackgroundMusic()
    }

    func enterStudio() {
        guard !studioActive else { return }
        studioActive = true
        stop()
    }

    func leaveStudio() {
        guard studioActive else { return }
        stop()
        studioActive = false
        syncBackgroundMusic()
    }

    private func syncBackgroundMusic() {
        guard !studioActive else { return }
        guard let target = backgroundScore else {
            if state != .idle || isPreparing || deferred != nil { stop() }
            return
        }
        if volume != backgroundVolume { setVolume(backgroundVolume) }
        guard !suspended, !interrupted, !automaticResumeBlocked else { return }
        if pendingScore == target && pendingLoop { return }
        if score == target && loopEnabled && (isPlaying || isPaused) {
            if isPreparing { cancelPending() }
            if isPaused && renderTask == nil { resume() }
            return
        }
        start(score: target, loop: true)
    }

    func setBackgrounded(_ value: Bool) {
        guard suspended != value else { return }
        suspended = value
        if value {
            suspendPlayback()
        } else {
            restorePlayback()
        }
    }

    private func suspendPlayback() {
        // Preserve the requested studio track even during a render or crossfade.
        if let pendingScore {
            let request = (pendingScore, pendingLoop)
            stop()
            if studioActive { deferred = request }
        } else if isPlaying {
            pause()
            resumePending = true
        } else if isPaused && renderTask != nil {
            cancelPending()
            resumePending = true
        }
    }

    private func blockAutomaticResume() {
        automaticResumeBlocked = true
        resumePending = false
        deferred = nil
    }

    private func restorePlayback() {
        guard !suspended, !interrupted, !automaticResumeBlocked else { return }
        if !studioActive {
            syncBackgroundMusic()
        } else if let deferred {
            start(score: deferred.score, loop: deferred.loop)
        } else if resumePending {
            resume()
        }
    }

    // MARK: - Public playback and gameplay

    func start(
        look: EnvoyAudioLook = .hellfire,
        seed: UInt64 = 42,
        bars: Int = 16,
        loop: Bool = true
    ) {
        var next = EnvoyScore(look: look, seed: seed, bars: bars)
        next.master.reverb = score.master.reverb
        start(score: next, loop: loop)
    }

    func start(
        fusion: EnvoyAudioFusion,
        seed: UInt64? = nil,
        bars: Int = 16,
        loop: Bool = true
    ) {
        start(
            score: .init(
                look: fusion.primary,
                fusion: fusion,
                seed: seed ?? fusion.seed,
                bars: bars
            ),
            loop: loop
        )
    }

    func start(
        score next: EnvoyScore,
        loop: Bool = true,
        transition duration: Double = 1.5
    ) {
        var next = next
        next.bars = min(128, max(1, next.bars))
        next.beats = min(4, max(3, next.beats))
        guard next.duration.isFinite, next.duration <= 240, next.duration > 0
        else {
            fail(AudioError.invalidSettings)
            return
        }
        guard !suspended, !interrupted else {
            if studioActive { deferred = (next, loop) }
            return
        }
        automaticResumeBlocked = false
        resumePending = false
        deferred = nil
        requestStart = .now
        timings = [:]
        timings["Graph"] = preparedGraphMS
        preparedGraphMS = nil
        cancelPending()
        pendingLoop = loop
        let id = UUID()
        requestID = id
        errorMessage = nil
        pendingScore = next
        isPreparing = true
        if !isPlaying {
            player.stop()
            select(next, loop: loop)
            state = .rendering
        }
        let song = next
        let memoryStart = ContinuousClock.now
        let hit = cache.firstIndex(where: { $0.score == song })
        timings["RAM"] = AudioTiming.measure("RAM", from: memoryStart)
        if let index = hit {
            let item = cache.remove(at: index)
            cache.append(item)
            cacheSource = .memory
            renderTask = Task {
                await accept(item.clip, song, loop, duration, request: id)
            }
            return
        }

        let rate = sampleRate
        let memoryEpoch = memoryGeneration
        let diskEpoch = diskGeneration
        let maintenance = diskMaintenance
        let storage = disk
        // Start lookup before graph preparation so both can make progress.
        let worker = Task.detached(priority: .userInitiated) {
            await maintenance?.value
            try Task.checkCancellation()
            let lookup = ContinuousClock.now
            let (key, cached) = try await storage.lookup(song, rate: rate)
            let diskMS = AudioTiming.measure("Disk", from: lookup)
            if let cached { return (cached, key, diskMS, Double?.none) }
            try Task.checkCancellation()
            let synthesis = ContinuousClock.now
            let clip = try EnvoyClip(song, rate: rate)
            let renderMS = AudioTiming.measure(
                "Synthesis + analysis",
                from: synthesis
            )
            return (clip, key, diskMS, Optional(renderMS))
        }
        renderTask = Task {
            do {
                let (rendered, key, diskMS, renderMS) =
                    try await withTaskCancellationHandler {
                        try await worker.value
                    } onCancel: {
                        worker.cancel()
                    }
                guard id == requestID, !Task.isCancelled else { return }
                timings["Disk"] = diskMS
                timings["Synthesis"] = renderMS
                cacheSource = renderMS == nil ? .disk : .generated
                if memoryEpoch == memoryGeneration
                    && rendered.bytes <= cacheLimit
                {
                    while cacheBytes + rendered.bytes > cacheLimit {
                        cacheBytes -= cache.removeFirst().clip.bytes
                    }
                    cache.append((song, rendered))
                    cacheBytes += rendered.bytes
                }
                await accept(rendered, song, loop, duration, request: id)
                guard id == requestID, !Task.isCancelled,
                    diskEpoch == diskGeneration,
                    renderMS != nil, let key
                else { return }
                persist(rendered, key: key, song: song, generation: diskEpoch)
            } catch {
                guard id == requestID, !Task.isCancelled else { return }
                renderTask = nil
                isPreparing = false
                pendingScore = nil
                if isPlaying {
                    errorMessage = error.localizedDescription
                } else {
                    fail(error)
                }
            }
        }
        // Only playback requests reach this point. Activation stays in configure().
        do {
            try prepareGraph()
            preparedGraphMS = nil
        } catch {
            worker.cancel()
            fail(error)
        }
    }

    func transition(to look: EnvoyAudioLook, duration: Double = 4) {
        var target = pendingScore ?? score
        target.look = look
        target.fusion = nil
        target.tempo = nil
        target.custom = nil
        start(score: target, loop: loopEnabled, transition: duration)
    }

    func setIntensity(_ level: Double) {
        guard level.isFinite else { return }
        var target = queuedGameScore ?? pendingScore ?? score
        target.intensity = (min(1, max(0, level)) * 20).rounded() / 20
        if isPreparing {
            queuedGameScore = target == pendingScore ? nil : target
            return
        }
        guard target != score else { return }
        if isPlaying {
            start(score: target, loop: loopEnabled, transition: 1)
        } else {
            score = target
        }
    }

    func update(_ game: EnvoyGameMusicState) {
        var target = pendingScore ?? score
        let level = game.intensity
        target.intensity = (level * 10).rounded() / 10
        let look: EnvoyAudioLook =
            game.cinematic
            ? .cinematic
            : (game.bossPhase > 0 || level >= 0.65
                ? .battle : (game.exploration > 0.5 ? .golden : .hellfire))
        target.look = look
        target.fusion = nil
        // Coalesce fast gameplay updates so a busy game cannot starve the renderer.
        if isPreparing {
            queuedGameScore = target == pendingScore ? nil : target
        } else if target != score || state == .idle {
            start(score: target, loop: true, transition: 3)
        }
    }

    private func select(_ song: EnvoyScore, loop: Bool) {
        score = song
        currentLook = song.look
        currentFusion = song.fusion
        currentSeed = song.seed
        loopEnabled = loop
    }

    func prewarm() {
        guard !configured, !interrupted, !studioActive else { return }
        do {
            try prepareGraph()
        } catch {
            // A real playback request retries and exposes any persistent error.
            AudioTiming.log.error(
                "Graph prewarm failed: \(error.localizedDescription)"
            )
        }
    }

    private func prepareGraph() throws {
        guard !configured else { return }
        let start = ContinuousClock.now
        let session = AVAudioSession.sharedInstance()
        try session.setCategory(.ambient, mode: .default)

        guard
            let format = AVAudioFormat(
                standardFormatWithSampleRate: sampleRate,
                channels: 2
            )
        else {
            throw AudioError.invalidFormat
        }

        for (node, unit) in [
            (player, pitch),
            (standby, nextPitch),
        ] {
            engine.attach(node)
            engine.attach(unit)

            engine.connect(
                node,
                to: unit,
                format: format
            )

            engine.connect(
                unit,
                to: engine.mainMixerNode,
                format: format
            )
        }

        engine.prepare()
        configured = true
        preparedGraphMS = AudioTiming.measure("Graph", from: start)
        timings["Graph"] = preparedGraphMS
    }

    private func configure() async throws {
        try prepareGraph()
        if !engine.isRunning {
            let session = AVAudioSession.sharedInstance()
            let activation = ContinuousClock.now
            let id = requestID

            if #available(iOS 27.0, *) {
                let activated = try await session.activate()

                guard activated else {
                    throw AudioError.activationFailed
                }
            } else {
                try session.setActive(true)
            }

            try Task.checkCancellation()

            guard requestID == id else {
                throw CancellationError()
            }

            timings["Activation"] = AudioTiming.measure(
                "Activation",
                from: activation
            )
            if !engine.isRunning {
                let start = ContinuousClock.now
                try engine.start()
                timings["Engine start"] = AudioTiming.measure(
                    "Engine start",
                    from: start
                )
            }
        }

        engine.mainMixerNode.outputVolume = volume
    }

    // No application render callback. AVAudioEngine consumes immutable PCM on its own thread.
    private func schedule(
        _ node: AVAudioPlayerNode,
        clip: EnvoyClip,
        loop: Bool,
        id: UUID
    ) {
        if loop {
            node.scheduleBuffer(clip.buffer, at: nil, options: .loops)
        } else {
            node.scheduleBuffer(
                clip.buffer,
                at: nil,
                options: [],
                completionCallbackType: .dataPlayedBack
            ) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self, self.playbackID == id, !self.isPreparing
                    else { return }
                    self.stop()
                }
            }
        }
    }

    private func accept(
        _ incoming: EnvoyClip,
        _ song: EnvoyScore,
        _ loop: Bool,
        _ seconds: Double,
        request id: UUID
    ) async {
        // Keep the task cancellable across session.activate(). A stale failure
        // must never call fail(), which stops the current owner's player.
        guard id == requestID, !Task.isCancelled else { return }
        do {
            try await configure()
        } catch {
            guard id == requestID, !Task.isCancelled else { return }
            renderTask = nil
            fail(error)
            return
        }
        guard id == requestID, !Task.isCancelled, !suspended, !interrupted
        else { return }
        renderTask = nil
        let token = UUID()
        guard isPlaying, duration > 0 else {
            player.stop()
            pitch.rate = 1
            player.volume = 1
            schedule(player, clip: incoming, loop: loop, id: token)
            timings["Play"] = AudioTiming.measure(
                "Request to player.play",
                from: requestStart
            )
            player.play()
            finish(incoming, song, loop, token)
            return
        }
        let beat = 60 / currentBPM
        let wait = beat - currentTime.truncatingRemainder(dividingBy: beat)
        let ratio = Float(currentBPM / song.settings.bpm)
        let fade = min(
            30,
            max(0.06, seconds.isFinite ? seconds : 1),
            song.duration * 0.4
        )
        standby.stop()
        standby.volume = 0
        nextPitch.rate = ratio
        schedule(standby, clip: incoming, loop: loop, id: token)
        timings["Play"] = AudioTiming.measure(
            "Request to standby.play",
            from: requestStart
        )
        standby.play(
            at: AVAudioTime(
                hostTime: mach_absolute_time()
                    + AVAudioTime.hostTime(forSeconds: wait)
            )
        )
        crossfade = Task {
            do {
                try await Task.sleep(for: .seconds(wait))
                let steps = max(2, Int(fade * 60))
                for i in 0...steps {
                    try Task.checkCancellation()
                    let t = Float(i) / Float(steps)
                    standby.volume = sinf(t * .pi / 2)
                    player.volume = cosf(t * .pi / 2)
                    nextPitch.rate = ratio + (1 - ratio) * t * t * (3 - 2 * t)
                    try await Task.sleep(for: .seconds(fade / Double(steps)))
                }
                try Task.checkCancellation()
                guard id == requestID else { return }
                player.stop()
                let previous = player
                player = standby
                standby = previous
                let oldPitch = pitch
                pitch = nextPitch
                nextPitch = oldPitch
                finish(incoming, song, loop, token)
            } catch { return }
        }
    }

    private func finish(
        _ incoming: EnvoyClip,
        _ song: EnvoyScore,
        _ loop: Bool,
        _ token: UUID
    ) {
        select(song, loop: loop)
        clip = incoming
        playbackID = token
        duration = Double(incoming.buffer.frameLength) / sampleRate
        isPreparing = false
        pendingScore = nil
        state = .playing
        if suspended || interrupted {
            pause()
            resumePending = true
        } else if let queued = queuedGameScore {
            queuedGameScore = nil
            start(score: queued, loop: loop, transition: 1)
        }
    }

    private func cancelPending() {
        queuedGameScore = nil
        requestID = UUID()
        renderTask?.cancel()
        renderTask = nil
        crossfade?.cancel()
        crossfade = nil
        fadeTask?.cancel()
        fadeTask = nil
        if configured {
            standby.stop()
            player.volume = 1
        }
        isPreparing = false
        pendingScore = nil
    }

    func pause() {
        guard isPlaying else { return }
        cancelPending()
        player.pause()
        state = .paused
    }

    func resume() {
        guard isPaused,
            !suspended,
            !interrupted
        else {
            return
        }

        automaticResumeBlocked = false
        resumePending = false
        renderTask?.cancel()

        let id = requestID

        renderTask = Task {
            guard id == requestID, !Task.isCancelled else { return }
            do {
                try await configure()

                guard id == requestID,
                    !Task.isCancelled,
                    isPaused,
                    !suspended,
                    !interrupted
                else {
                    return
                }

                player.play()
                state = .playing
                renderTask = nil

            } catch {
                guard id == requestID,
                    !Task.isCancelled
                else {
                    return
                }

                renderTask = nil
                fail(error)
            }
        }
    }

    func togglePlayback() {
        switch state {
        case .playing: pause()
        case .paused: resume()
        case .rendering: stop()
        case .idle, .failed: restart()
        }
    }

    func restart() {
        let song = score
        stop()
        start(score: song, loop: loopEnabled)
    }

    func stop() {
        deferred = nil
        cancelPending()
        playbackID = UUID()
        resumePending = false
        if configured {
            player.stop()
            engine.stop()
        }
        clip = nil
        duration = 0
        state = .idle
    }

    // MARK: - Playback Position

    var currentTime: Double {

        guard configured,
            isPlaying || isPaused,
            let nodeTime = player.lastRenderTime,
            let playerTime = player.playerTime(
                forNodeTime: nodeTime
            ),
            playerTime.sampleRate > 0
        else {

            return 0
        }

        let elapsed = max(
            0,
            Double(playerTime.sampleTime) / playerTime.sampleRate
        )

        if loopEnabled && duration > 0 {

            return elapsed.truncatingRemainder(
                dividingBy: duration
            )
        }

        return min(elapsed, duration)
    }

    var progress: Double {

        guard duration > 0 else { return 0 }

        return min(
            1,
            max(0, currentTime / duration)
        )
    }

    // MARK: - Volume

    func setVolume(_ value: Float) {

        guard value.isFinite else { return }

        volume = min(1, max(0, value))

        engine.mainMixerNode.outputVolume = volume
    }

    func setReverb(_ value: Float) {
        guard value.isFinite else { return }
        var target = pendingScore ?? score
        target.master.reverb = Double(min(100, max(0, value))) / 100
        guard target != (pendingScore ?? score) else { return }
        if isPlaying || isRendering {
            start(score: target, loop: loopEnabled)
        } else {
            score = target
        }
    }

    func setLoop(_ enabled: Bool) {
        guard enabled != loopEnabled else { return }
        loopEnabled = enabled
        if isPlaying || isRendering {
            start(score: pendingScore ?? score, loop: enabled)
        } else if isPaused {
            stop()
        }
    }

    // MARK: - Fade In

    func fadeIn(duration: Double = 1.5) {

        guard isPlaying else { return }

        player.volume = 0

        fade(
            to: 1,
            duration: duration
        )
    }

    // MARK: - Fade Out

    func fadeOut(duration: Double = 1.5) {

        guard isPlaying else { return }

        fade(
            to: 0,
            duration: duration,
            stopAfterFade: true
        )
    }

    private func fade(
        to target: Float,
        duration: Double,
        stopAfterFade: Bool = false
    ) {

        fadeTask?.cancel()

        let initialVolume = player.volume

        let safeDuration =
            duration.isFinite
            ? min(30, max(0.01, duration))
            : 1.5

        let steps = max(
            1,
            Int(safeDuration * 60)
        )

        let interval =
            safeDuration / Double(steps)

        let id = requestID

        fadeTask = Task {

            for step in 1...steps {

                guard !Task.isCancelled,
                    requestID == id
                else {

                    return
                }

                let progress =
                    Float(step) / Float(steps)

                // Smoothstep interpolation

                let t =
                    progress * progress * (3 - 2 * progress)

                player.volume =
                    initialVolume + (target - initialVolume) * t

                do {

                    try await Task.sleep(
                        for: .seconds(interval)
                    )

                } catch {

                    return
                }
            }

            guard !Task.isCancelled,
                requestID == id
            else {

                return
            }

            player.volume = target

            fadeTask = nil

            if stopAfterFade {

                stop()
            }
        }
    }

    // MARK: - Cache management

    private func persist(
        _ clip: EnvoyClip,
        key: String,
        song: EnvoyScore,
        generation: Int
    ) {
        Task(priority: .utility) {
            do {
                try await disk.store(
                    clip,
                    key: key,
                    song: song,
                    rate: sampleRate,
                    generation: generation
                )
                guard generation == diskGeneration else { return }
                await refreshDiskStats()
            } catch {
                if generation == diskGeneration {
                    cacheError = error.localizedDescription
                }
            }
        }
    }

    func refreshDiskStats() async {
        let epoch = diskGeneration
        do {
            let stats = try await disk.prune()
            guard epoch == diskGeneration else { return }
            diskStats = stats
        } catch {
            cacheError = error.localizedDescription
        }
    }

    func clearMemoryCache() {
        memoryGeneration += 1
        cache.removeAll()
        cacheBytes = 0
    }

    func clearDiskCache() {
        diskGeneration += 1
        maintainDisk(clear: true)
    }

    func setDiskLimit(_ megabytes: Int) {
        diskLimitMB = min(2048, max(0, megabytes))
        maintainDisk(clear: false)
    }

    private func maintainDisk(clear: Bool) {
        let previous = diskMaintenance
        let epoch = diskGeneration
        let bytes = diskLimitMB * 1_048_576
        diskMaintenance = Task {
            await previous?.value
            do {
                if clear { try await disk.clear(generation: epoch) }
                let stats = try await disk.prune(limit: bytes)
                guard epoch == diskGeneration else { return }
                diskStats = stats
                cacheError = nil
            } catch {
                cacheError = error.localizedDescription
            }
        }
    }

    func clearCache() {
        clearMemoryCache()
        clearDiskCache()
    }

    // MARK: - Error Handling

    private func fail(_ error: Error) {

        stop()

        errorMessage = error.localizedDescription

        state = .failed
    }

    private enum AudioError: LocalizedError {
        case invalidFormat
        case invalidSettings
        case activationFailed

        var errorDescription: String? {
            switch self {
            case .invalidFormat:
                "Invalid audio format."

            case .invalidSettings:
                "Invalid audio configuration."

            case .activationFailed:
                "Audio session activation failed."
            }
        }
    }
}
