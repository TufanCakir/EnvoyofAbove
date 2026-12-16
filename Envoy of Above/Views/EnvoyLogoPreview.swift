//
//  EnvoyLogoPreview.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

@MainActor
struct EnvoyLogoPreview: View {

    // MARK: - Environment

    @Environment(\.dismiss)
    private var dismiss

    // MARK: - State

    @State private var selectedLook: ArtworkLook = .hellfire
    @State private var selectedPanel: PreviewPanel = .material

    @State private var seed = 42
    @State private var scale = 0.87
    @State private var rotation = 0.0
    @State private var transparent = true

    private let materials = ArtworkLook.allCases

    // MARK: - Theme

    private let gold = EnvoyMenuTheme.gold
    private let muted = EnvoyMenuTheme.secondary

    // MARK: - Panel

    private enum PreviewPanel: String, CaseIterable {

        case material = "Material"
        case geometry = "Geometry"
        case seed = "Seed"
    }

    // MARK: - Body

    var body: some View {

        GeometryReader { geometry in

            ZStack {

                EnvoyStudioBackground()

                if geometry.size.width > geometry.size.height {

                    landscapeLayout(size: geometry.size)

                } else {

                    portraitLayout(size: geometry.size)
                }
            }
        }
        .foregroundStyle(Color.envoyTextPrimary)
        .preferredColorScheme(.dark)
        .tint(gold)
    }

    // MARK: - Portrait

    private func portraitLayout(
        size: CGSize
    ) -> some View {

        let previewHeight =
            size.width.isFinite
            ? max(1, min(size.width - 32, 420))
            : 1

        return ScrollView {
            VStack(spacing: 20) {
                navigation

                engineHeader

                artworkPreview
                    .frame(height: previewHeight)

                controlPanel

                randomizeButton

                footer
            }
            .padding(16)
            .frame(maxWidth: 560)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
    }

    // MARK: - Landscape

    private func landscapeLayout(
        size: CGSize
    ) -> some View {

        VStack(spacing: 12) {

            navigation

            HStack(alignment: .top, spacing: 20) {

                artworkPreview
                    .frame(
                        maxWidth: .infinity,
                        maxHeight: .infinity
                    )

                ScrollView {

                    VStack(spacing: 16) {

                        engineHeader

                        controlPanel

                        randomizeButton

                        footer
                    }
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollIndicators(.hidden)
                .frame(
                    width: size.width.isFinite
                        ? max(1, min(size.width * 0.44, 420))
                        : 1
                )
            }
        }
        .padding(16)
    }

    // MARK: - Navigation

    private var navigation: some View {

        HStack {

            EnvoyNavigationButton(
                "RETURN",
                symbol: "chevron.left"
            ) {

                dismiss()
            }

            Spacer()

            EnvoyNavigationButton(
                "RESET",
                symbol: "arrow.counterclockwise"
            ) {

                reset()
            }
        }
    }

    // MARK: - Header

    private var engineHeader: some View {

        VStack(spacing: 10) {

            Text("MATERIAL LAB")
                .font(
                    .system(
                        size: 24,
                        weight: .medium,
                        design: .serif
                    )
                )
                .tracking(5)
                .foregroundStyle(gold)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)

            Text("PROCEDURAL FORGE")
                .font(.system(size: 9))
                .tracking(4)
                .foregroundStyle(muted)

            EnvoyMenuDivider()
                .frame(maxWidth: 240)
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Artwork Preview

    private var artworkPreview: some View {

        GeometryReader { geometry in
            let width = geometry.size.width
            let height = geometry.size.height

            let side =
                width.isFinite && height.isFinite
                ? max(1, min(width - 24, height - 100))
                : 1

            ZStack {

                Rectangle()
                    .fill(Color.envoyVoid)

                forgeCircle
                    .frame(
                        width: side * 0.85,
                        height: side * 0.85
                    )

                VStack(spacing: 8) {

                    EnvoyFireLogo(
                        look: selectedLook,
                        scale: scale,
                        rotation: rotation,
                        seed: seed,
                        transparent: transparent
                    )
                    .frame(
                        width: side,
                        height: side
                    )
                    .accessibilityLabel("Procedural sigil")

                    Text(selectedLook.rawValue.uppercased())
                        .font(
                            .system(
                                size: 13,
                                weight: .medium,
                                design: .serif
                            )
                        )
                        .tracking(3)
                        .foregroundStyle(gold)
                        .multilineTextAlignment(.center)

                    Text(
                        "SEED \(String(format: "%05d", seed))"
                    )
                    .font(
                        .system(
                            size: 9,
                            design: .monospaced
                        )
                    )
                    .tracking(2)
                    .foregroundStyle(muted)
                }

                previewInformation
            }
            .frame(
                maxWidth: .infinity,
                maxHeight: .infinity
            )
            .clipped()
            .envoyFrame(ornamented: true)
        }
    }

    // MARK: - Forge Circle

    private var forgeCircle: some View {

        ZStack {

            Circle()
                .stroke(
                    Color.envoyBorder,
                    lineWidth: 1
                )

            Circle()
                .stroke(
                    gold.opacity(0.12),
                    style: StrokeStyle(
                        lineWidth: 1,
                        dash: [2, 8]
                    )
                )
                .padding(8)

            Circle()
                .stroke(
                    gold.opacity(0.06),
                    lineWidth: 1
                )
                .padding(20)

            ForEach(0..<4) { index in

                VStack {

                    Rectangle()
                        .fill(gold.opacity(0.5))
                        .frame(width: 5, height: 5)
                        .rotationEffect(.degrees(45))

                    Spacer()
                }
                .rotationEffect(
                    .degrees(Double(index) * 90)
                )
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var previewInformation: some View {

        VStack {

            HStack {

                Text("SIGIL")

                Spacer()

                Text("METAL")
            }

            Spacer()

            HStack {

                Text(transparent ? "ALPHA" : "OPAQUE")

                Spacer()

                Text(
                    "\(Int(scale * 100))% SCALE"
                )
            }
        }
        .font(
            .system(
                size: 8,
                design: .monospaced
            )
        )
        .tracking(2)
        .foregroundStyle(muted)
        .padding(12)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Control Panel

    private var controlPanel: some View {

        VStack(spacing: 20) {

            panelNavigation

            Group {

                switch selectedPanel {

                case .material:
                    materialControls

                case .geometry:
                    geometryControls

                case .seed:
                    seedControls
                }
            }
            .frame(maxWidth: .infinity)
        }
        .padding(EnvoyDesign.panelInset)
        .envoyPanel()
    }

    // MARK: - Custom Tabs

    private var panelNavigation: some View {

        HStack(spacing: 4) {

            ForEach(
                PreviewPanel.allCases,
                id: \.self
            ) { panel in

                EnvoyStudioTab(panel.rawValue, selected: selectedPanel == panel)
                {
                    selectedPanel = panel
                }
            }
        }
    }

    // MARK: - Material

    private var materialControls: some View {

        VStack(spacing: 16) {

            sectionLabel("SELECT MATERIAL")

            HStack(spacing: 8) {

                EnvoyArrowButton(
                    symbol: "chevron.left",
                    label: "Previous material"
                ) {

                    changeMaterial(by: -1)
                }

                VStack(spacing: 8) {

                    Text(selectedLook.rawValue.uppercased())
                        .font(
                            .system(
                                size: 14,
                                weight: .medium,
                                design: .serif
                            )
                        )
                        .tracking(2)
                        .foregroundStyle(gold)
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.65)

                    Text(
                        "\(materialIndex + 1) / \(materials.count)"
                    )
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(muted)
                }
                .frame(maxWidth: .infinity)

                EnvoyArrowButton(
                    symbol: "chevron.right",
                    label: "Next material"
                ) {

                    changeMaterial(by: 1)
                }
            }

            materialIndicators

            EnvoyMenuDivider()

            Button {

                if let look =
                    materials
                    .filter({ $0 != selectedLook })
                    .randomElement()
                {

                    selectedLook = look
                }

            } label: {

                Text("RANDOM MATERIAL")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(EnvoyMenuButtonStyle())
        }
    }

    private var materialIndicators: some View {

        HStack(spacing: 4) {

            ForEach(
                materials.indices,
                id: \.self
            ) { index in

                Button {

                    selectedLook = materials[index]

                } label: {

                    Rectangle()
                        .fill(
                            index == materialIndex
                                ? gold
                                : gold.opacity(0.15)
                        )
                        .frame(width: 7, height: 7)
                        .rotationEffect(.degrees(45))
                        .frame(
                            maxWidth: .infinity,
                            minHeight: 44
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(
                    materials[index].rawValue
                )
                .accessibilityAddTraits(
                    index == materialIndex
                        ? .isSelected
                        : []
                )
            }
        }
    }

    // MARK: - Geometry

    private var geometryControls: some View {

        VStack(spacing: 16) {

            parameterControl(
                "SCALE",
                value: $scale,
                range: 0.1...1,
                step: 0.01,
                display: "\(Int(scale * 100))%"
            )

            EnvoyMenuDivider()

            parameterControl(
                "ROTATION",
                value: $rotation,
                range: -180...180,
                step: 1,
                display: "\(Int(rotation))°"
            )

            EnvoyMenuDivider()

            HStack {

                sectionLabel("BACKGROUND")

                Spacer()

                Button {

                    transparent.toggle()

                } label: {

                    HStack(spacing: 8) {

                        Image(systemName: "chevron.left")

                        Text(
                            transparent
                                ? "ALPHA"
                                : "OPAQUE"
                        )

                        Image(systemName: "chevron.right")
                    }
                    .font(
                        .system(
                            size: 11,
                            design: .serif
                        )
                    )
                    .foregroundStyle(gold)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Background")
                .accessibilityValue(
                    transparent
                        ? "Transparent"
                        : "Opaque"
                )
            }
        }
    }

    // MARK: - Custom Parameter Control

    private func parameterControl(
        _ title: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double,
        display: String
    ) -> some View {

        VStack(spacing: 10) {

            HStack {

                sectionLabel(title)

                Spacer()

                Text(display)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(gold)
            }

            HStack(spacing: 8) {

                EnvoyArrowButton(
                    symbol: "minus",
                    label: "Decrease \(title)"
                ) {

                    value.wrappedValue = max(
                        range.lowerBound,
                        value.wrappedValue - step
                    )
                }

                EnvoyForgeSlider(
                    value: value,
                    range: range,
                    step: step,
                    title: title
                )

                EnvoyArrowButton(
                    symbol: "plus",
                    label: "Increase \(title)"
                ) {

                    value.wrappedValue = min(
                        range.upperBound,
                        value.wrappedValue + step
                    )
                }
            }
        }
    }

    // MARK: - Seed

    private var seedControls: some View {

        VStack(spacing: 16) {

            sectionLabel("GENERATION SEED")

            HStack {

                EnvoyArrowButton(
                    symbol: "minus",
                    label: "Decrease seed"
                ) {

                    seed = max(0, seed - 1)
                }

                TextField(
                    "Seed",
                    value: $seed,
                    format: .number.grouping(.never)
                )
                .font(
                    .system(
                        size: 24,
                        weight: .light,
                        design: .monospaced
                    )
                )
                .foregroundStyle(gold)
                .keyboardType(.numberPad)
                .multilineTextAlignment(.center)
                .textFieldStyle(.plain)
                .frame(maxWidth: .infinity)
                .onChange(of: seed) { _, value in

                    seed = min(99999, max(0, value))
                }

                EnvoyArrowButton(
                    symbol: "plus",
                    label: "Increase seed"
                ) {

                    seed = min(99999, seed + 1)
                }
            }

            EnvoyMenuDivider()

            Button {

                seed = Int.random(in: 0...99999)

            } label: {

                Text("RANDOM SEED")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(EnvoyMenuButtonStyle())

            Text("SAME SEED. SAME CREATION.")
                .font(.system(size: 8))
                .tracking(2)
                .foregroundStyle(muted)
        }
    }

    // MARK: - Components

    private func sectionLabel(
        _ title: String
    ) -> some View {

        Text(title)
            .font(
                .system(
                    size: 10,
                    weight: .medium,
                    design: .serif
                )
            )
            .tracking(2)
            .foregroundStyle(muted)
    }

    // MARK: - Randomize

    private var randomizeButton: some View {

        Button(action: randomize) {

            Text("RANDOMIZE")
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(EnvoyMenuButtonStyle())
    }

    // MARK: - Material Navigation

    private var materialIndex: Int {

        materials.firstIndex(of: selectedLook) ?? 0
    }

    private func changeMaterial(by offset: Int) {

        guard !materials.isEmpty else { return }

        let index = (materialIndex + offset + materials.count) % materials.count

        selectedLook = materials[index]
    }

    // MARK: - Randomization

    private func randomize() {

        selectedLook =
            materials.randomElement() ?? .hellfire

        seed = Int.random(in: 0...99999)

        scale = Double.random(in: 0.65...0.90)

        rotation = Double.random(in: -20...20)
    }

    // MARK: - Reset

    private func reset() {

        selectedLook = .hellfire
        selectedPanel = .material

        seed = 42
        scale = 0.87
        rotation = 0
        transparent = true
    }

    // MARK: - Footer

    private var footer: some View {

        VStack(spacing: 6) {

            EnvoyMenuDivider()
                .frame(maxWidth: 180)

            Text("ENVOY ENGINE")
                .font(
                    .system(
                        size: 10,
                        weight: .medium,
                        design: .serif
                    )
                )
                .tracking(4)

            Text("PURE CODE. PURE CREATION.")
                .font(.system(size: 8))
                .tracking(2)
        }
        .foregroundStyle(muted)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 8)
    }
}

// MARK: - Previews

#Preview("Portrait") {

    EnvoyLogoPreview()
}

#Preview("Landscape", traits: .landscapeLeft) {

    EnvoyLogoPreview()
}
