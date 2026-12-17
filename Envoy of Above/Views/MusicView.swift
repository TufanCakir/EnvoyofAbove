//
//  MusicView.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 12.12.26.
//

import SwiftUI

struct MusicView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var searchText = ""
    let music: GameMusic
    // MARK: - Tracks
    private var filteredTracks: [Int] {
        let query = searchText.trimmingCharacters(
            in: .whitespacesAndNewlines
        )
        guard !query.isEmpty else {
            return Array(music.tracks.indices)
        }
        return music.tracks.indices.filter {
            music.tracks[$0].localizedStandardContains(query)
        }
    }
    private var canPlay: Bool {
        !changingTrack && music.isEnabled && !music.isLoading
            && !music.loadFailed && !music.tracks.isEmpty
    }
    // MARK: - Body
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var changingTrack = false

    var body: some View {
        GeometryReader { geometry in
            let wide =
                geometry.size.width >= 760
                && !dynamicTypeSize.isAccessibilitySize
            VStack(spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("SOUNDTRACK")
                            .font(.system(.title2, design: .serif))
                            .tracking(3)
                            .foregroundStyle(Color.envoyGold)
                            .accessibilityAddTraits(.isHeader)
                        Text("ECHOES OF THE PACT")
                            .font(.caption2.monospaced())
                            .foregroundStyle(Color.envoyTextSecondary)
                    }
                    Spacer()
                    EnvoyNavigationButton("RETURN", symbol: "chevron.left") {
                        dismiss()
                    }
                }
                .padding(.horizontal, 20)
                EnvoyMenuDivider()
                ScrollView {
                    if wide {
                        HStack(alignment: .top, spacing: 20) {
                            playerColumn.frame(maxWidth: .infinity)
                            library.frame(maxWidth: .infinity)
                        }.padding(20)
                    } else {
                        VStack(spacing: 20) {
                            playerColumn
                            library
                        }.padding(16).frame(maxWidth: 560)
                            .frame(maxWidth: .infinity)
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .background { EnvoyStudioBackground().ignoresSafeArea() }
        .tint(Color.envoyGoldLight)
        .preferredColorScheme(.dark)
        .accessibilityAction(.escape) { dismiss() }
    }

    private var playerColumn: some View {
        VStack(spacing: 16) {
            player.envoyPanel(ornamented: true)
            MusicSettingsControls(music: music).envoyPanel()
        }
    }

    private var library: some View {
        VStack(spacing: 12) {
            HStack {
                Image(systemName: "magnifyingglass")
                TextField("Search soundtrack", text: $searchText)
                    .autocorrectionDisabled()
                if !searchText.isEmpty {
                    Button {
                        searchText = ""
                    } label: {
                        Image(systemName: "xmark")
                    }
                    .accessibilityLabel("Clear search")
                }
            }
            .foregroundStyle(Color.envoyGold)
            .padding(12)
            .background(Color.envoyVoid)
            .overlay { Rectangle().strokeBorder(Color.envoyBorder) }
            trackList
        }.envoyPanel(ornamented: true)
    }

    // MARK: - Player
    private var player: some View {
        VStack(spacing: 22) {
            artwork
            playerHeader
            if music.isLoading {
                loadingState
            } else if music.loadFailed {
                errorState
            } else if music.tracks.isEmpty {
                emptyState
            } else {
                playbackTimeline
            }
            playbackControls
        }
        .frame(maxWidth: .infinity)
    }
    // MARK: - Artwork
    // MARK: - Artwork
    private var artwork: some View {
        ZStack {
            Circle().strokeBorder(Color.envoyGold.opacity(0.25))
            Circle().strokeBorder(
                Color.envoyGold.opacity(0.45),
                style: StrokeStyle(lineWidth: 1, dash: [2, 6])
            ).padding(10)
            Circle().strokeBorder(Color.envoyBorder).padding(20)
            GameIcon(id: GameJSON.crown.rawValue).padding(38)
        }
        .frame(width: 180, height: 180)
        .accessibilityHidden(true)
    }
    // MARK: - Header
    private var playerHeader: some View {
        VStack(spacing: 8) {
            Text("ENVOY OF ABOVE")
                .font(.caption.weight(.semibold))
                .tracking(3)
                .foregroundStyle(Color.envoyGoldLight)
            Text(music.title)
                .font(.system(.title2, design: .serif).weight(.medium))
                .foregroundStyle(Color.envoyGoldLight)
                .multilineTextAlignment(.center)

            if !music.tracks.isEmpty {
                Text(
                    "Original Soundtrack · \(music.selectedIndex + 1) of \(music.tracks.count)"
                )
                .font(.caption)
                .foregroundStyle(Color.envoyTextSecondary)
            }
            playbackStatus
        }
    }
    private var playbackStatus: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(
                    music.isPlaying
                        ? Color.envoyGoldLight
                        : Color.secondary
                )
                .frame(width: 6, height: 6)
            Text(statusText)
                .font(.caption2.weight(.semibold))
                .tracking(1.2)
        }
        .foregroundStyle(
            music.isPlaying
                ? Color.envoyGoldLight
                : Color.secondary
        )
        .accessibilityElement(children: .combine)
    }
    private var statusText: LocalizedStringKey {
        if !music.isEnabled {
            return "DISABLED"
        }
        if music.isLoading {
            return "PREPARING"
        }
        if music.loadFailed {
            return "UNAVAILABLE"
        }
        if music.tracks.isEmpty {
            return "NO TRACKS"
        }
        return music.isPlaying ? "NOW PLAYING" : "PAUSED"
    }
    // MARK: - Timeline
    private var playbackTimeline: some View {
        TimelineView(
            .animation(
                minimumInterval: 0.1,
                paused: !music.isPlaying
            )
        ) { _ in
            let duration = music.duration
            let elapsed = music.position
            let progress = normalizedProgress(
                elapsed: elapsed,
                duration: duration
            )
            VStack(spacing: 10) {
                if !music.waveform.isEmpty {
                    waveform(progress: progress)
                }
                ProgressView(value: progress)
                    .tint(Color.envoyGoldLight)
                HStack {
                    Text(time(elapsed))
                    Spacer()
                    Text(time(duration))
                }
                .font(.caption.monospacedDigit())
                .foregroundStyle(Color.envoyTextSecondary)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Playback Progress")
            .accessibilityValue(
                "\(time(elapsed)) of \(time(duration))"
            )
        }
    }
    private func normalizedProgress(
        elapsed: TimeInterval,
        duration: TimeInterval
    ) -> Double {
        guard elapsed.isFinite,
            duration.isFinite,
            duration > 0
        else {
            return 0
        }
        return min(1, max(0, elapsed / duration))
    }
    // MARK: - Waveform
    private func waveform(progress: Double) -> some View {
        Canvas { context, size in
            let samples = music.waveform
            guard !samples.isEmpty,
                size.width > 0,
                size.height > 0
            else {
                return
            }
            let strideSize = max(1, Int(ceil(Double(samples.count) / 160)))
            let count = (samples.count - 1) / strideSize + 1
            let step = size.width / CGFloat(count)
            var playedPath = Path()
            var remainingPath = Path()
            for index in 0..<count {
                let start = index * strideSize
                let end = start + min(strideSize, samples.count - start)
                let value = samples[start..<end].reduce(CGFloat.zero) {
                    peak,
                    sample in
                    let v = CGFloat(sample)
                    return v.isFinite ? max(peak, abs(v)) : peak
                }
                let normalized =
                    value.isFinite
                    ? min(1, max(0, value))
                    : 0
                let height = max(
                    3,
                    size.height * normalized * 0.9
                )
                let rect = CGRect(
                    x: CGFloat(index) * step + step * 0.15,
                    y: (size.height - height) / 2,
                    width: step * 0.7,
                    height: height
                )
                let bar = Path(
                    roundedRect: rect,
                    cornerRadius: step * 0.35
                )
                let played =
                    Double(index) / Double(count)
                    < progress
                if played {
                    playedPath.addPath(bar)
                } else {
                    remainingPath.addPath(bar)
                }
            }
            context.fill(
                remainingPath,
                with: .color(
                    Color.envoyGoldLight.opacity(0.20)
                )
            )
            context.fill(
                playedPath,
                with: .color(Color.envoyGoldLight)
            )
        }
        .frame(height: 76)
        .accessibilityHidden(true)
    }
    // MARK: - Playback Controls
    private var playbackControls: some View {
        HStack(spacing: 12) {
            playbackButton(
                icon: "backward.end.fill",
                title: "Previous Track"
            ) {
                changeTrack { await music.previousTrack() }
            }
            .disabled(music.tracks.count < 2)
            Button {
                music.togglePlayback()
            } label: {
                Image(
                    systemName: music.isPlaying
                        ? "pause.fill"
                        : "play.fill"
                )
                .font(.system(size: 26, weight: .semibold))
                .contentTransition(.symbolEffect(.replace))
                .foregroundStyle(Color.envoyVoid)
                .frame(width: 68, height: 68)
                .background(
                    Color.envoyGoldLight,
                    in: Rectangle()
                )
            }
            .buttonStyle(.plain)
            .accessibilityLabel(
                music.isPlaying ? "Pause" : "Play"
            )
            playbackButton(
                icon: "forward.end.fill",
                title: "Next Track"
            ) {
                changeTrack { await music.nextTrack() }
            }
            .disabled(music.tracks.count < 2)
            playbackButton(
                icon: "arrow.counterclockwise",
                title: "Restart Track"
            ) {
                music.restart()
            }
        }
        .frame(maxWidth: .infinity)
        .disabled(!canPlay)
        .opacity(canPlay ? 1 : 0.4)
    }
    private func playbackButton(
        icon: String,
        title: LocalizedStringKey,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 20, weight: .medium))
                .foregroundStyle(Color.envoyGold)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }
    private func changeTrack(_ action: @escaping @MainActor () async -> Void) {
        guard !changingTrack, !music.isLoading else { return }
        changingTrack = true
        Task { @MainActor in
            defer { changingTrack = false }
            await action()
        }
    }
    // MARK: - Track List
    private var trackList: some View {
        LazyVStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("Tracks")
                    .font(.title3.bold())
                Spacer()
                Text("\(filteredTracks.count) songs")
                    .font(.caption)
                    .foregroundStyle(Color.envoyTextSecondary)
            }
            .padding(.bottom, 16)
            if filteredTracks.isEmpty {
                ContentUnavailableView(
                    "No Tracks Found",
                    systemImage: "music.note",
                    description: Text(
                        "Try a different search."
                    )
                )
            } else {
                ForEach(filteredTracks, id: \.self) { index in
                    trackRow(index)
                    Divider()
                        .padding(.leading, 40)
                }
            }
        }
        .disabled(music.isLoading || changingTrack)
    }
    private func trackRow(_ index: Int) -> some View {
        let selected = index == music.selectedIndex
        return Button {
            changeTrack {
                guard music.tracks.indices.contains(index) else { return }
                await music.selectTrack(index)
            }
        } label: {
            HStack(spacing: 14) {
                Text(
                    String(format: "%02d", index + 1)
                )
                .font(.caption.monospacedDigit())
                .foregroundStyle(Color.envoyTextSecondary)
                .frame(width: 26, alignment: .leading)
                Text(music.tracks[index])
                    .font(
                        .subheadline.weight(
                            selected ? .semibold : .regular
                        )
                    )
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 12)
                Image(
                    systemName: selected
                        ? "waveform"
                        : "play"
                )
                .font(.system(size: 16))
                .symbolEffect(
                    .variableColor,
                    options: .repeating,
                    isActive: selected && music.isPlaying && !reduceMotion
                )
            }
            .foregroundStyle(
                selected
                    ? Color.envoyGoldLight
                    : Color.primary
            )
            .padding(10)
            .background(selected ? Color.envoyElevated : Color.envoySurface)
            .overlay {
                Rectangle().strokeBorder(
                    selected ? Color.envoyGold : Color.envoyBorder
                )
            }
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(
            selected ? .isSelected : []
        )
    }
    // MARK: - States
    private var loadingState: some View {
        VStack(spacing: 12) {
            ProgressView()
                .tint(Color.envoyGoldLight)
            Text("Preparing music...")
                .font(.caption)
                .foregroundStyle(Color.envoyTextSecondary)
        }
        .frame(maxWidth: .infinity)
        .frame(minHeight: 110)
    }
    private var errorState: some View {
        ContentUnavailableView(
            "Music Unavailable",
            systemImage: "exclamationmark.triangle",
            description: Text(
                "The soundtrack could not be loaded."
            )
        )
    }
    private var emptyState: some View {
        ContentUnavailableView(
            "No Music",
            systemImage: "music.note",
            description: Text(
                "The soundtrack is empty."
            )
        )
    }
    // MARK: - Time
    private func time(_ seconds: TimeInterval) -> String {
        guard seconds.isFinite,
            seconds >= 0,
            seconds < Double(Int.max)
        else {
            return "0:00"
        }
        let whole = Int(seconds)
        return String(
            format: "%d:%02d",
            whole / 60,
            whole % 60
        )
    }
}
// MARK: - Music Settings
struct MusicSettingsControls: View {
    let music: GameMusic
    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            musicToggle
            volumeControls
        }
        .tint(Color.envoyGoldLight)
    }
    // MARK: - Toggle
    private var musicToggle: some View {
        Button {
            music.setEnabled(!music.isEnabled)
        } label: {
            HStack {
                Label("Music", systemImage: "music.note")
                Spacer()
                Text(music.isEnabled ? "◆ ON" : "◇ OFF")
                    .font(.caption.monospaced())
                    .padding(10)
                    .background(Color.envoyElevated)
                    .overlay { Rectangle().strokeBorder(Color.envoyGoldDark) }
            }
            .foregroundStyle(Color.envoyGold)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Music")
        .accessibilityValue(music.isEnabled ? "On" : "Off")
    }
    // MARK: - Volume
    private var volumeControls: some View {
        VStack(spacing: 10) {
            HStack {
                Text("Volume")
                    .font(.caption)
                    .foregroundStyle(Color.envoyTextSecondary)
                Spacer()
                Text(
                    music.volume,
                    format: .percent.precision(
                        .fractionLength(0)
                    )
                )
                .font(.caption.monospacedDigit())
                .foregroundStyle(Color.envoyTextSecondary)
            }
            HStack(spacing: 12) {
                Image(systemName: "speaker.fill")
                    .accessibilityHidden(true)
                Slider(
                    value: Binding(
                        get: { music.volume },
                        set: music.setVolume
                    ),
                    in: 0...1
                )
                .accessibilityLabel("Music Volume")
                Image(systemName: "speaker.wave.3.fill")
                    .accessibilityHidden(true)
            }
            .foregroundStyle(Color.envoyTextSecondary)
        }
        .disabled(!music.isEnabled)
        .opacity(music.isEnabled ? 1 : 0.4)
    }
}
