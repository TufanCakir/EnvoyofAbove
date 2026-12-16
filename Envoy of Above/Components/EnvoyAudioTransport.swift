//
//  EnvoyAudioTransport.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

struct EnvoyAudioTransport: View {
    private let audio = EnvoyAudioEngine.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 8) {
            TimelineView(
                .animation(
                    minimumInterval: reduceMotion ? 0.5 : 0.05,
                    paused: !audio.isPlaying
                )
            ) { _ in
                let reading = audio.reading
                VStack(spacing: 6) {
                    HStack {
                        Text(audio.state.rawValue.uppercased())
                        Spacer()
                        Text(audio.section.uppercased())
                        Spacer()
                        Text("\(Int(audio.currentBPM.rounded())) BPM")
                    }
                    .font(.caption.monospaced())
                    .foregroundStyle(Color.envoyGold)
                    HStack(spacing: 10) {
                        EnvoyAudioSigil(
                            color: .flameOrange,
                            secondaryColor: .envoyGold,
                            isActive: audio.isPlaying || audio.isPaused
                        )
                        .frame(width: 64, height: 64)
                        Canvas { context, size in
                            var path = Path()
                            for (i, sample) in reading.waveform.enumerated() {
                                let point = CGPoint(
                                    x: CGFloat(i) * size.width / 127,
                                    y: size.height
                                        * (0.5 - CGFloat(sample) * 0.49)
                                )
                                if i == 0 {
                                    path.move(to: point)
                                } else {
                                    path.addLine(to: point)
                                }
                            }
                            context.stroke(
                                path,
                                with: .color(.audioWaveform),
                                lineWidth: 1.3
                            )
                        }
                        .frame(height: 60)
                        .accessibilityLabel("Rendered waveform")
                        VStack {
                            meter("L", reading.rms.x, reading.peak.x)
                            meter("R", reading.rms.y, reading.peak.y)
                        }
                        .frame(width: 87)
                    }
                    ProgressView(value: audio.progress)
                        .overlay {
                            GeometryReader { proxy in
                                ForEach(audio.sectionMarkers, id: \.self) {
                                    position in
                                    Rectangle().fill(Color.envoyGoldLight)
                                        .frame(width: 1, height: 8)
                                        .offset(
                                            x: proxy.size.width * position,
                                            y: -2
                                        )
                                }
                            }
                            .accessibilityHidden(true)
                        }
                        .accessibilityLabel("Song position")
                    HStack {
                        Text(time(audio.currentTime))
                        Spacer()
                        Text(audio.currentTrackName).lineLimit(1)
                        Spacer()
                        Text(time(audio.duration))
                    }
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(Color.envoyTextSecondary)
                }
            }

            HStack(spacing: 4) {
                control("repeat", "Loop", active: audio.loopEnabled) {
                    audio.setLoop(!audio.loopEnabled)
                }
                control("backward.end.fill", "Restart") { audio.restart() }
                    .disabled(audio.state == .idle || audio.isPreparing)
                control(
                    audio.isPlaying ? "pause.fill" : "play.fill",
                    audio.isPlaying ? "Pause" : "Play"
                ) {
                    audio.togglePlayback()
                }
                .disabled(audio.state == .idle || audio.isRendering)
                control("stop.fill", "Stop") { audio.stop() }
                Slider(
                    value: Binding(
                        get: { Double(audio.volume) },
                        set: { audio.setVolume(Float($0)) }
                    ),
                    in: 0...1
                )
                .accessibilityLabel("Monitor volume")
            }
            if let error = audio.errorMessage {
                Text(error).font(.caption).foregroundStyle(Color.audioFailed)
            }
        }
        .padding(10)
        .envoyPanel(ornamented: true)
    }

    private func time(_ seconds: Double) -> String {
        String(format: "%02d:%02d", Int(seconds) / 60, Int(seconds) % 60)
    }

    private func meter(_ name: String, _ rms: Float, _ peak: Float) -> some View
    {
        let db = 20 * log10f(max(0.00001, peak))
        return VStack(spacing: 2) {
            Text(
                "\(name)  \(db.formatted(.number.precision(.fractionLength(1)))) dB"
            )
            .font(.caption2.monospacedDigit())
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Rectangle().fill(Color.envoyBorder)
                    Rectangle().fill(Color.envoyGold).frame(
                        width: proxy.size.width * CGFloat(min(1, rms))
                    )
                    Rectangle().fill(Color.flameOrange).frame(width: 2)
                        .offset(
                            x: max(
                                0,
                                proxy.size.width * CGFloat(min(1, peak)) - 2
                            )
                        )
                }
            }
            .frame(height: 5)
        }
        .accessibilityElement(children: .combine)
    }

    private func control(
        _ symbol: String,
        _ title: String,
        active: Bool = false,
        action: @escaping @MainActor () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .frame(width: 44, height: 44)
                .envoyControl(selected: active)
        }
        .accessibilityLabel(title)
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}

#Preview {
    EnvoyAudioTransport().padding().background(Color.envoyBackground)
}
