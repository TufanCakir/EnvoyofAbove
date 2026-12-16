//
//  SettingsView.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

struct SettingsView: View {

    let onClose: () -> Void

    // MARK: - Environment

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    // MARK: - Audio

    @AppStorage("menuMusicEnabled")
    private var musicEnabled = true

    @AppStorage("menuMusicVolume")
    private var musicVolume = 0.5

    @AppStorage("menuMusicLook")
    private var musicLook: EnvoyAudioLook = .cinematic

    // MARK: - Graphics

    @AppStorage("gameFrameRate")
    private var frameRate = 60

    // MARK: - Controls

    @AppStorage("gameHapticsEnabled")
    private var hapticsEnabled = true

    @AppStorage("gameHUDLayout")
    private var hudLayout = "adaptive"

    // MARK: - State

    @State private var showResetConfirmation = false

    // MARK: - Theme

    private let gold = EnvoyMenuTheme.gold

    // MARK: - Body

    var body: some View {

        GeometryReader { geometry in

            let isWide = geometry.size.width >= 650

            VStack(spacing: 0) {

                header
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)

                EnvoyMenuDivider()

                ScrollView {

                    VStack(spacing: 20) {

                        settingsLayout(isWide: isWide)

                        resetButton

                        footer
                    }
                    .padding(20)
                    .frame(maxWidth: isWide ? 960 : 520)
                    .frame(maxWidth: .infinity)
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .background {
            Color.black
                .ignoresSafeArea()
        }
        .preferredColorScheme(.dark)
        .tint(gold)
        .confirmationDialog(
            "Restore default settings?",
            isPresented: $showResetConfirmation,
            titleVisibility: .visible
        ) {

            Button(
                "Restore Defaults",
                role: .destructive,
                action: resetSettings
            )

            Button("Cancel", role: .cancel) {}

        } message: {

            Text(
                "Audio, graphics, display and control settings will be reset."
            )
        }
        .accessibilityAction(.escape) {
            onClose()
        }
    }

    // MARK: - Adaptive Layout

    private func settingsLayout(
        isWide: Bool
    ) -> some View {

        LazyVGrid(
            columns: Array(
                repeating: GridItem(
                    .flexible(),
                    spacing: 16,
                    alignment: .top
                ),
                count: isWide ? 2 : 1
            ),
            alignment: .center,
            spacing: 16
        ) {

            audioSection

            graphicsSection

            displaySection

            controlsSection
        }
    }

    // MARK: - Header

    private var header: some View {

        HStack(spacing: 14) {

            GameIcon(id: "settings")
                .frame(width: 42, height: 42)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 5) {

                Text("SETTINGS")
                    .font(
                        .system(
                            size: 24,
                            weight: .light,
                            design: .serif
                        )
                    )
                    .tracking(4)
                    .foregroundStyle(gold)
                    .accessibilityAddTraits(.isHeader)

                Text("ENVOY OF ABOVE")
                    .font(
                        .system(
                            size: 9,
                            design: .monospaced
                        )
                    )
                    .tracking(2)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            Button(action: onClose) {

                GameIcon(id: "close")
                    .frame(width: 22, height: 22)
                    .frame(width: 44, height: 44)
                    .background {
                        Circle()
                            .fill(gold.opacity(0.05))
                    }
                    .overlay {
                        Circle()
                            .strokeBorder(
                                gold.opacity(0.25)
                            )
                    }
                    .contentShape(Circle())
            }
            .buttonStyle(EnvoyButtonStyle())
            .accessibilityLabel("Close settings")
        }
    }

    // MARK: - Audio

    private var audioSection: some View {

        settingsSection("AUDIO") {

            Toggle(
                "Background Music",
                isOn: $musicEnabled
            )

            sectionDivider

            VStack(alignment: .leading, spacing: 10) {

                HStack {

                    Text("Music Volume")

                    Spacer()

                    Text(
                        musicVolume,
                        format: .percent
                            .precision(.fractionLength(0))
                    )
                    .monospacedDigit()
                    .foregroundStyle(gold)
                }

                Slider(
                    value: $musicVolume,
                    in: 0...1,
                    step: 0.01
                )
                .accessibilityLabel("Music volume")
            }
            .disabled(!musicEnabled)

            sectionDivider

            Picker(
                "Music Style",
                selection: $musicLook
            ) {

                ForEach(
                    EnvoyAudioLook.allCases,
                    id: \.self
                ) { look in

                    Text(
                        String(describing: look)
                            .capitalized
                    )
                    .tag(look)
                }
            }
            .pickerStyle(.menu)
            .disabled(!musicEnabled)
        }
    }

    // MARK: - Graphics

    private var graphicsSection: some View {

        settingsSection("GRAPHICS") {

            settingLabel("Frame Rate")

            Picker(
                "Frame Rate",
                selection: $frameRate
            ) {

                Text("30 FPS").tag(30)

                Text("60 FPS").tag(60)

                Text("120 FPS").tag(120)
            }
            .pickerStyle(.segmented)

            Text(frameRateDescription)
                .font(.caption)
                .foregroundStyle(.secondary)

            sectionDivider

            HStack {

                Text("Target Frame Rate")

                Spacer()

                Text("\(frameRate) FPS")
                    .monospacedDigit()
                    .foregroundStyle(gold)
            }
        }
    }

    private var frameRateDescription: String {

        switch frameRate {

        case 30:
            "Lower power consumption."

        case 60:
            "Balanced performance and visual fluidity."

        case 120:
            "Maximum fluidity on supported devices."

        default:
            "Actual performance depends on your device."
        }
    }

    // MARK: - Display

    private var displaySection: some View {

        settingsSection("DISPLAY") {

            settingLabel("HUD Layout")

            Picker(
                "HUD Layout",
                selection: $hudLayout
            ) {

                Text("Adaptive")
                    .tag("adaptive")

                Text("Compact")
                    .tag("compact")
            }
            .pickerStyle(.segmented)

            Text(hudLayoutDescription)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var hudLayoutDescription: String {

        switch hudLayout {

        case "compact":
            "Uses the standard HUD arrangement."

        default:
            "Adjusts the HUD to portrait and landscape layouts."
        }
    }

    // MARK: - Controls

    private var controlsSection: some View {

        settingsSection("CONTROLS") {

            Toggle(
                "Haptic Feedback",
                isOn: $hapticsEnabled
            )

            Text(
                "Physical feedback during movement and combat."
            )
            .font(.caption)
            .foregroundStyle(.secondary)
        }
    }

    // MARK: - Reusable Section

    private func settingsSection<Content: View>(
        _ title: String,
        @ViewBuilder content: () -> Content
    ) -> some View {

        VStack(alignment: .leading, spacing: 16) {

            HStack(spacing: 10) {

                Rectangle()
                    .fill(gold)
                    .frame(width: 4, height: 4)
                    .rotationEffect(.degrees(45))

                Text(title)
                    .font(
                        .system(
                            size: 11,
                            weight: .medium,
                            design: .monospaced
                        )
                    )
                    .tracking(3)
                    .foregroundStyle(gold)
                    .accessibilityAddTraits(.isHeader)

                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [
                                gold.opacity(0.4),
                                .clear,
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(height: 1)
            }

            content()
                .font(.subheadline)
        }
        .padding(16)
        .frame(
            maxWidth: .infinity,
            alignment: .leading
        )
        .background {

            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [
                            gold.opacity(0.055),
                            gold.opacity(0.015),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
        }
        .overlay {

            Rectangle()
                .strokeBorder(
                    gold.opacity(0.2),
                    lineWidth: 1
                )
                .allowsHitTesting(false)
        }
    }

    // MARK: - Components

    private func settingLabel(
        _ title: String
    ) -> some View {

        Text(title)
            .font(.subheadline)
            .foregroundStyle(.secondary)
    }

    private var sectionDivider: some View {

        Rectangle()
            .fill(gold.opacity(0.12))
            .frame(height: 1)
            .accessibilityHidden(true)
    }

    // MARK: - Reset

    private var resetButton: some View {

        Button {

            showResetConfirmation = true

        } label: {

            Text("RESTORE DEFAULTS")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(EnvoyMenuButtonStyle())
    }

    private func resetSettings() {

        withAnimation(
            reduceMotion
                ? nil
                : .easeInOut(duration: 0.2)
        ) {

            musicEnabled = true
            musicVolume = 0.5
            musicLook = .cinematic

            frameRate = 60
            hapticsEnabled = true
            hudLayout = "adaptive"
        }
    }

    // MARK: - Footer

    private var footer: some View {

        VStack(spacing: 8) {

            EnvoyMenuDivider()

            Text("POWERED BY ENVOY ENGINE")
                .tracking(3)

            Text("VERSION \(appVersion)")
                .tracking(2)
        }
        .font(
            .system(
                size: 9,
                design: .monospaced
            )
        )
        .foregroundStyle(.secondary)
        .padding(.top, 8)
    }

    private var appVersion: String {

        Bundle.main.object(
            forInfoDictionaryKey:
                "CFBundleShortVersionString"
        ) as? String ?? "1.0"
    }
}

// MARK: - Previews

#Preview("Portrait") {

    SettingsView(onClose: {})
}

#Preview("Landscape", traits: .landscapeLeft) {

    SettingsView(onClose: {})
}
