//
//  EnvoyAudioMenu.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

struct EnvoyAudioMenu: View {

    @Binding var musicEnabled: Bool
    @Binding var musicVolume: Double
    @Binding var musicLook: EnvoyAudioLook

    let onClose: () -> Void

    var body: some View {

        EnvoyGameMenu(
            title: "Audio",
            subtitle: "Sound Configuration",
            onClose: onClose
        ) {

            musicControl

            soundtrackControl
                .disabled(!musicEnabled)

            volumeControl
                .disabled(!musicEnabled)

        }
    }

    // MARK: - Music

    private var musicControl: some View {

        HStack {

            menuLabel("MUSIC")

            Spacer()

            Button {

                musicEnabled.toggle()

            } label: {

                HStack(spacing: 14) {

                    Image(systemName: "chevron.left")

                    Text(musicEnabled ? "ON" : "OFF")
                        .frame(minWidth: EnvoyDesign.target)

                    Image(systemName: "chevron.right")
                }
                .font(
                    .system(
                        size: 13,
                        design: .serif
                    )
                )
                .foregroundStyle(EnvoyMenuTheme.gold)
                .frame(minHeight: EnvoyDesign.target)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Music")
            .accessibilityValue(
                musicEnabled ? "On" : "Off"
            )
        }
    }

    // MARK: - Soundtrack

    private var soundtrackControl: some View {

        VStack(alignment: .leading, spacing: EnvoyDesign.spacing) {

            menuLabel("SOUNDTRACK")

            HStack(spacing: 8) {

                EnvoyArrowButton(
                    symbol: "chevron.left",
                    label: "Previous soundtrack"
                ) {

                    changeSoundtrack(by: -1)
                }

                Text(musicLook.rawValue.uppercased())
                    .font(EnvoyDesign.buttonFont)
                    .tracking(2)
                    .foregroundStyle(
                        musicEnabled
                            ? EnvoyMenuTheme.gold : EnvoyMenuTheme.disabled
                    )
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)

                EnvoyArrowButton(
                    symbol: "chevron.right",
                    label: "Next soundtrack"
                ) {

                    changeSoundtrack(by: 1)
                }
            }

            Text(
                "\(Int(musicLook.settings.bpm.rounded())) BPM"
            )
            .font(.caption2.monospacedDigit())
            .foregroundStyle(EnvoyMenuTheme.secondary)
            .frame(maxWidth: .infinity)
        }
    }

    // MARK: - Volume

    private var volumeControl: some View {

        VStack(spacing: EnvoyDesign.spacing) {

            HStack {

                menuLabel("VOLUME")

                Spacer()

                Text("\(Int(musicVolume * 100))%")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(
                        musicEnabled
                            ? EnvoyMenuTheme.gold : EnvoyMenuTheme.disabled
                    )
            }

            EnvoyVolumeBar(value: $musicVolume)
        }
    }

    // MARK: - Components

    private func menuLabel(
        _ title: String
    ) -> some View {

        Text(title)
            .font(EnvoyDesign.controlFont)
            .tracking(3)
            .foregroundStyle(EnvoyMenuTheme.secondary)
    }

    private func changeSoundtrack(by offset: Int) {

        let looks = EnvoyAudioLook.allCases

        guard
            let index = looks.firstIndex(
                of: musicLook
            ), !looks.isEmpty
        else {
            return
        }

        let next =
            (index + offset + looks.count)
            % looks.count

        musicLook = looks[next]
    }
}

// MARK: - Game Volume Bar

struct EnvoyVolumeBar: View {

    @Binding var value: Double

    var body: some View {
        EnvoyForgeSlider(
            value: $value,
            range: 0...1,
            step: 0.05,
            title: "Volume",
            segments: 20,
            showsPercentage: true
        )
    }
}

#Preview {

    ZStack {

        Color.envoyBackground.ignoresSafeArea()

        EnvoyAudioMenu(
            musicEnabled: .constant(true),
            musicVolume: .constant(0.5),
            musicLook: .constant(.cinematic),
            onClose: {}
        )
        .padding()
    }
    .preferredColorScheme(.dark)
}
