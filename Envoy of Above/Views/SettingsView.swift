
//
//  SettingsView.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

struct SettingsView: View {

    // MARK: - Dependencies

    let music: GameMusic
    let onClose: () -> Void

    // MARK: - Environment

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    @Environment(\.dynamicTypeSize)
    private var dynamicTypeSize

    // MARK: - Defaults

    private enum Defaults {
        static let frameRate = 60
        static let hapticsEnabled = true
        static let hudLayout = "adaptive"
        static let musicEnabled = true
        static let musicVolume = 0.4
    }

    // MARK: - Storage

    @AppStorage("gameFrameRate")
    private var frameRate = Defaults.frameRate

    @AppStorage("gameHapticsEnabled")
    private var hapticsEnabled = Defaults.hapticsEnabled

    @AppStorage("gameHUDLayout")
    private var hudLayout = Defaults.hudLayout

    // MARK: - State

    @State private var showResetConfirmation = false

    // MARK: - Theme

    private let gold = EnvoyMenuTheme.gold

    private static let appVersion =
        Bundle.main.object(
            forInfoDictionaryKey: "CFBundleShortVersionString"
        ) as? String ?? "1.0"

    // MARK: - Frame Rate

    private enum FrameRate: Int, CaseIterable, Identifiable {
        case low = 30
        case standard = 60
        case high = 120

        var id: Int { rawValue }

        var title: String {
            "\(rawValue) FPS"
        }

        var description: LocalizedStringKey {
            switch self {
            case .low:
                "Lower power consumption."

            case .standard:
                "Balanced performance and visual fluidity."

            case .high:
                "Maximum fluidity on supported devices."
            }
        }
    }

    // MARK: - HUD Layout

    private enum HUDLayout: String, CaseIterable, Identifiable {
        case adaptive
        case compact

        var id: String { rawValue }

        var title: LocalizedStringKey {
            switch self {
            case .adaptive:
                "Adaptive"

            case .compact:
                "Compact"
            }
        }

        var description: LocalizedStringKey {
            switch self {
            case .adaptive:
                "Adjusts to portrait and landscape layouts."

            case .compact:
                "Uses the standard HUD arrangement."
            }
        }
    }

    // MARK: - Selection

    private var selectedFrameRate: FrameRate {
        FrameRate(rawValue: frameRate) ?? .standard
    }

    private var selectedHUDLayout: HUDLayout {
        HUDLayout(rawValue: hudLayout) ?? .adaptive
    }

    // MARK: - Body

    var body: some View {
        GeometryReader { geometry in
            let isWide =
                geometry.size.width >= 650 &&
                !dynamicTypeSize.isAccessibilitySize

            VStack(spacing: 0) {
                header
                    .padding(.horizontal, 20)
                    .padding(.vertical, 12)

                EnvoyMenuDivider()

                ScrollView {
                    VStack(spacing: 24) {
                        settingsLayout(isWide: isWide)

                        resetButton

                        footer
                    }
                    .padding(20)
                    .frame(maxWidth: isWide ? 960 : 520)
                    .frame(maxWidth: .infinity)
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollIndicators(.hidden)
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
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) {
            onClose()
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 14) {
            GameIcon(id: GameJSON.settings.rawValue)
                .frame(width: 40, height: 40)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text("SETTINGS")
                    .font(
                        .system(
                            .title2,
                            design: .serif,
                            weight: .light
                        )
                    )
                    .tracking(3)
                    .foregroundStyle(gold)
                    .accessibilityAddTraits(.isHeader)

                Text("ENVOY OF ABOVE")
                    .font(.caption2.monospaced())
                    .tracking(2)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            Button(action: onClose) {
                GameIcon(id: GameJSON.close.rawValue)
                    .frame(width: 24, height: 24)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(EnvoyButtonStyle())
            .accessibilityLabel("Close settings")
        }
    }

    // MARK: - Layout

    @ViewBuilder
    private func settingsLayout(
        isWide: Bool
    ) -> some View {
        if isWide {
            HStack(alignment: .top, spacing: 32) {
                VStack(spacing: 24) {
                    audioSection

                    sectionDivider

                    graphicsSection
                }
                .frame(maxWidth: .infinity)

                VStack(spacing: 24) {
                    displaySection

                    sectionDivider

                    controlsSection
                }
                .frame(maxWidth: .infinity)
            }
        } else {
            VStack(spacing: 24) {
                audioSection

                sectionDivider

                graphicsSection

                sectionDivider

                displaySection

                sectionDivider

                controlsSection
            }
        }
    }

    // MARK: - Audio

    private var audioSection: some View {
        settingsSection("AUDIO") {
            MusicSettingsControls(music: music)
        }
    }

    // MARK: - Graphics

    private var graphicsSection: some View {
        settingsSection("GRAPHICS") {
            Text("Frame Rate")
                .font(.subheadline.weight(.medium))

            Picker(
                "Frame Rate",
                selection: $frameRate
            ) {
                ForEach(FrameRate.allCases) { option in
                    Text(option.title)
                        .tag(option.rawValue)
                }
            }
            .pickerStyle(
                .segmented
            )
            .accessibilityLabel("Target Frame Rate")

            description(selectedFrameRate.description)
        }
    }

    // MARK: - Display

    private var displaySection: some View {
        settingsSection("DISPLAY") {
            Text("HUD Layout")
                .font(.subheadline.weight(.medium))

            Picker(
                "HUD Layout",
                selection: $hudLayout
            ) {
                ForEach(HUDLayout.allCases) { option in
                    Text(option.title)
                        .tag(option.rawValue)
                }
            }
            .pickerStyle(.segmented)

            description(selectedHUDLayout.description)
        }
    }

    // MARK: - Controls

    private var controlsSection: some View {
        settingsSection("CONTROLS") {
            Toggle(
                "Haptic Feedback",
                isOn: $hapticsEnabled
            )
            .font(.subheadline.weight(.medium))

            description(
                "Physical feedback during movement and combat."
            )
        }
    }

    // MARK: - Section

    private func settingsSection<Content: View>(
        _ title: LocalizedStringKey,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader(title)

            content()
        }
        .frame(
            maxWidth: .infinity,
            alignment: .leading
        )
    }

    private func sectionHeader(
        _ title: LocalizedStringKey
    ) -> some View {
        HStack(spacing: 10) {
            Rectangle()
                .fill(gold)
                .frame(width: 5, height: 5)
                .rotationEffect(.degrees(45))
                .accessibilityHidden(true)

            Text(title)
                .font(.caption.monospaced().weight(.medium))
                .tracking(3)
                .foregroundStyle(gold)
                .accessibilityAddTraits(.isHeader)

            Spacer(minLength: 0)
        }
    }

    private func description(
        _ text: LocalizedStringKey
    ) -> some View {
        Text(text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(
                horizontal: false,
                vertical: true
            )
    }

    private var sectionDivider: some View {
        Rectangle()
            .fill(gold.opacity(0.15))
            .frame(height: 1)
            .accessibilityHidden(true)
    }

    // MARK: - Reset

    private var resetButton: some View {
        Button {
            showResetConfirmation = true
        } label: {
            Text("RESTORE DEFAULTS")
                .font(.caption.weight(.medium))
                .tracking(2)
                .foregroundStyle(gold)
                .frame(maxWidth: .infinity)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(EnvoyButtonStyle())
    }

    private func resetSettings() {
        withAnimation(
            reduceMotion
                ? nil
                : .easeInOut(duration: 0.2)
        ) {
            frameRate = Defaults.frameRate
            hapticsEnabled = Defaults.hapticsEnabled
            hudLayout = Defaults.hudLayout
        }

        music.setVolume(Defaults.musicVolume)
        music.setEnabled(Defaults.musicEnabled)
    }

    // MARK: - Footer

    private var footer: some View {
        VStack(spacing: 8) {
            EnvoyMenuDivider()

            Text("POWERED BY ENVOY ENGINE")
                .tracking(3)

            Text("VERSION \(Self.appVersion)")
                .tracking(2)
        }
        .font(.caption2.monospaced())
        .foregroundStyle(.secondary)
        .padding(.top, 8)
    }
}

// MARK: - Previews

#Preview("Portrait") {
    SettingsView(
        music: GameMusic(),
        onClose: {}
    )
}

#Preview("Landscape", traits: .landscapeLeft) {
    SettingsView(
        music: GameMusic(),
        onClose: {}
    )
}
