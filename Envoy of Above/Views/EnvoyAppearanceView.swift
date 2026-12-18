//
//  EnvoyAppearanceView.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 18.12.26.
//

import SwiftUI

struct EnvoyAppearanceView: View {

    @Binding var selection: ArtworkLook

    private let columns = [
        GridItem(
            .adaptive(minimum: 100),
            spacing: 12
        )
    ]

    var body: some View {
        VStack(spacing: 20) {

            selectedPreview

            ornament

            LazyVGrid(
                columns: columns,
                spacing: 12
            ) {
                ForEach(
                    ArtworkLook.allCases,
                    id: \.self
                ) { look in
                    presetButton(look)
                }
            }

            ornament

            Text(selection.rawValue.uppercased())
                .font(
                    .system(
                        .caption,
                        design: .serif,
                        weight: .medium
                    )
                )
                .tracking(3)
                .foregroundStyle(EnvoyMenuTheme.gold)

            Text("Selection saved automatically")
                .font(.caption2)
                .foregroundStyle(EnvoyMenuTheme.muted)
        }
    }

    // MARK: - Selected Preview

    private var selectedPreview: some View {
        ZStack {

            Color.black

            EnvoyFireBackground(
                intensity: 1,
                sparks: true,
                look: selection
            )

            VStack(spacing: 0) {

                EnvoyFireLogo(
                    look: selection,
                    scale: 0.85,
                    rotation: 15,
                    seed: 128
                )
                .frame(width: 100, height: 100)

                EnvoyFireText(
                    title: "ENVOY OF ABOVE",
                    look: selection,
                    scale: 0.65,
                    heat: 0.12,
                    distortion: 0.15,
                    seed: 42
                )
                .frame(height: 44)
            }
        }
        .frame(height: 180)
        .clipped()
        .overlay {
            Rectangle()
                .strokeBorder(
                    EnvoyMenuTheme.gold.opacity(0.4),
                    lineWidth: 1
                )
        }
        .accessibilityHidden(true)
    }

    // MARK: - Preset Button

    private func presetButton(
        _ look: ArtworkLook
    ) -> some View {

        let isSelected = selection == look

        return Button {
            selection = look
        } label: {
            VStack(spacing: 8) {

                ZStack(alignment: .topTrailing) {

                    presetArtwork(look)

                    if isSelected {
                        GameIcon(
                            id: GameJSON.confirm.rawValue
                        )
                        .frame(width: 20, height: 20)
                        .padding(6)
                    }
                }
                .frame(height: 90)
                .clipped()
                .overlay {
                    Rectangle()
                        .strokeBorder(
                            EnvoyMenuTheme.gold.opacity(
                                isSelected ? 1 : 0.2
                            ),
                            lineWidth: isSelected ? 2 : 1
                        )
                }

                Text(look.rawValue)
                    .font(
                        .system(
                            .caption2,
                            design: .serif,
                            weight: .medium
                        )
                    )
                    .foregroundStyle(
                        isSelected
                            ? EnvoyMenuTheme.gold
                            : EnvoyMenuTheme.muted
                    )
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .frame(minHeight: 32)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(EnvoyButtonStyle())
        .accessibilityLabel(look.rawValue)
        .accessibilityAddTraits(
            isSelected ? .isSelected : []
        )
    }

    // MARK: - Static Artwork

    private func presetArtwork(
        _ look: ArtworkLook
    ) -> some View {

        ZStack {
            Color.black

            EnvoyArtworkView(
                configuration: ArtworkConfiguration(
                    look: look,
                    effects: look.settings,
                    showLogo: false,
                    showSparks: false,
                    backgroundIntensity: 1
                ),
                fillsContainer: true
            )

            EnvoyFireLogo(
                look: look,
                scale: 0.85,
                rotation: 15,
                seed: 128
            )
            .frame(width: 64, height: 64)
        }
        .accessibilityHidden(true)
    }

    // MARK: - Ornament

    private var ornament: some View {
        HStack(spacing: 12) {

            ornamentLine

            Rectangle()
                .fill(EnvoyMenuTheme.gold)
                .frame(width: 5, height: 5)
                .rotationEffect(.degrees(45))

            ornamentLine
        }
        .accessibilityHidden(true)
    }

    private var ornamentLine: some View {
        Rectangle()
            .fill(
                LinearGradient(
                    colors: [
                        .clear,
                        EnvoyMenuTheme.gold.opacity(0.5),
                        .clear,
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .frame(height: 1)
    }
}

// MARK: - Preview

#Preview {
    @Previewable @State var selection: ArtworkLook = .original

    ScrollView {
        EnvoyAppearanceView(
            selection: $selection
        )
        .padding(20)
    }
    .background(Color.black)
    .preferredColorScheme(.dark)
}
