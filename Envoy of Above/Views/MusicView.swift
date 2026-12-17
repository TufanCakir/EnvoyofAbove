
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
        music.isEnabled &&
        !music.isLoading &&
        !music.loadFailed &&
        !music.tracks.isEmpty
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 24) {
                    player
                    MusicSettingsControls(music: music)
                    Divider()
                    trackList
                }
                .padding(20)
                .frame(maxWidth: 680)
                .frame(maxWidth: .infinity)
            }
            .background(Color.envoyVoid)
            .navigationTitle("Soundtrack")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(
                text: $searchText,
                prompt: "Search soundtrack"
            )
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                }
            }
        }
        .tint(Color.envoyGoldLight)
        .preferredColorScheme(.dark)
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
        GameIcon(id: GameJSON.crown.rawValue)
            .frame(width: 128, height: 128)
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
                .font(.title2.weight(.bold))
                .multilineTextAlignment(.center)
                .contentTransition(.numericText())

            if !music.tracks.isEmpty {
                Text(
                    "Original Soundtrack · \(music.selectedIndex + 1) of \(music.tracks.count)"
                )
                .font(.caption)
                .foregroundStyle(.secondary)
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
                .foregroundStyle(.secondary)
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

            let step = size.width / CGFloat(samples.count)

            var playedPath = Path()
            var remainingPath = Path()

            for (index, amplitude) in samples.enumerated() {
                let value = CGFloat(amplitude)

                let normalized = value.isFinite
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
                    Double(index) / Double(samples.count)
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
        HStack(spacing: 24) {

            playbackButton(
                icon: "backward.end.fill",
                title: "Previous Track"
            ) {
                Task {
                    await music.previousTrack()
                }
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
                    in: Circle()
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
                Task {
                    await music.nextTrack()
                }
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
                .foregroundStyle(.primary)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
    }

    // MARK: - Track List

    private var trackList: some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("Tracks")
                    .font(.title3.bold())

                Spacer()

                Text("\(filteredTracks.count) songs")
                    .font(.caption)
                    .foregroundStyle(.secondary)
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
        .disabled(music.isLoading)
    }

    private func trackRow(_ index: Int) -> some View {
        let selected = index == music.selectedIndex

        return Button {
            Task {
                await music.selectTrack(index)
            }
        } label: {
            HStack(spacing: 14) {
                Text(
                    String(format: "%02d", index + 1)
                )
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 26, alignment: .leading)

                Text(music.tracks[index])
                    .font(.subheadline.weight(
                        selected ? .semibold : .regular
                    ))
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
                    isActive: selected && music.isPlaying
                )
            }
            .foregroundStyle(
                selected
                ? Color.envoyGoldLight
                : Color.primary
            )
            .padding(.vertical, 14)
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
                .foregroundStyle(.secondary)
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
        Toggle(
            isOn: Binding(
                get: { music.isEnabled },
                set: music.setEnabled
            )
        ) {
            Label(
                "Music",
                systemImage: "music.note"
            )
            .font(.subheadline.weight(.medium))
        }
    }

    // MARK: - Volume

    private var volumeControls: some View {
        VStack(spacing: 10) {
            HStack {
                Text("Volume")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Spacer()

                Text(
                    music.volume,
                    format: .percent.precision(
                        .fractionLength(0)
                    )
                )
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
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
            .foregroundStyle(.secondary)
        }
        .disabled(!music.isEnabled)
        .opacity(music.isEnabled ? 1 : 0.4)
    }
}
