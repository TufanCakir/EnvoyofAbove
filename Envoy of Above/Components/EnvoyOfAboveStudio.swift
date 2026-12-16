//
//  EnvoyOfAboveStudio.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 15.12.26.
//

import SwiftUI
import UniformTypeIdentifiers

@MainActor
struct EnvoyOfAboveStudio: View {

    // MARK: - Environment

    @Environment(\.dismiss)
    private var dismiss

    // MARK: - State

    @State private var configuration = ArtworkConfiguration()

    @State private var selectedPanel: StudioPanel = .canvas
    @State private var effectPanel: EffectPanel = .grade
    @State private var renderMode: ArtworkRenderMode = .artwork
    @State private var artworkURL: URL?
    @State private var isExporting = false

    @State private var showPrince = false
    @State private var showError = false
    @State private var errorMessage = ""

    @FocusState private var editingText: Bool

    // MARK: - Theme

    private let gold = EnvoyMenuTheme.gold
    private let muted = EnvoyMenuTheme.secondary

    // MARK: - Render Configuration

    private var snapshot: ArtworkConfiguration {

        var result = configuration

        if renderMode == .background {

            result.showLogo = false
            result.showTitle = false
            result.transparentBackground = false
        }

        if result.preset == .appIcon {

            result.transparentBackground = false
        }

        return result
    }

    private var hasFlameGeometry: Bool {

        snapshot.showLogo || (snapshot.showTitle && !snapshot.title.isEmpty)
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
        .onChange(of: configuration) { _, _ in
            artworkURL = nil
        }
        .onChange(of: renderMode) { _, _ in
            artworkURL = nil
        }
        .sheet(isPresented: $showPrince) {
            PrinceStudioPreview()
        }
        .alert("Export failed", isPresented: $showError) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(errorMessage)
        }
    }

    // MARK: - Share Artwork

    private var shareButton: some View {
        VStack(spacing: 8) {
            if isExporting {
                ProgressView()
                    .tint(gold)

                Text("SYNTHESIZING ARTWORK")
                    .font(.system(size: 9))
                    .tracking(3)
                    .foregroundStyle(gold)

            } else if let artworkURL {
                ShareLink(item: artworkURL) {
                    Label(
                        "SHARE ARTWORK",
                        systemImage: "square.and.arrow.up"
                    )
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(EnvoyMenuButtonStyle())

            } else {
                Button {
                    editingText = false

                    Task {
                        await prepareArtwork()
                    }
                } label: {
                    Label(
                        "GENERATE PNG",
                        systemImage: "photo"
                    )
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(EnvoyMenuButtonStyle())
            }
        }
    }

    // MARK: - Portrait

    private func portraitLayout(
        size: CGSize
    ) -> some View {

        VStack(spacing: 12) {

            navigation

            ScrollView {

                VStack(spacing: 16) {

                    engineHeader

                    artworkPreview
                        .frame(
                            height: min(
                                max(1, size.width - 32),
                                380
                            )
                        )

                    panelPicker

                    panelContent

                    footer
                }
                .padding(.bottom, 12)
                .frame(maxWidth: 600)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)

            shareButton
        }
        .padding(16)
    }

    // MARK: - Landscape

    private func landscapeLayout(
        size: CGSize
    ) -> some View {

        VStack(spacing: 12) {

            navigation

            HStack(alignment: .top, spacing: 16) {

                artworkPreview
                    .frame(
                        maxWidth: .infinity,
                        maxHeight: .infinity
                    )

                VStack(spacing: 12) {

                    engineHeader

                    panelPicker

                    ScrollView {

                        VStack(spacing: 16) {

                            panelContent

                            footer
                        }
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .scrollIndicators(.hidden)
                    .scrollDismissesKeyboard(.interactively)

                    shareButton
                }
                .frame(
                    width: min(
                        size.width * 0.46,
                        460
                    )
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

            Button("Kronprinz") {
                showPrince = true
            }
            .foregroundStyle(gold)

            Spacer()

            if editingText {

                EnvoyNavigationButton(
                    "DONE",
                    symbol: "checkmark"
                ) {

                    editingText = false
                }

            } else {

                EnvoyNavigationButton(
                    "RESET",
                    symbol: "arrow.counterclockwise"
                ) {

                    reset()
                }
            }
        }
        .disabled(isExporting)
    }

    // MARK: - Header

    private var engineHeader: some View {

        VStack(spacing: 8) {

            Text("ARTWORK STUDIO")
                .font(
                    .system(
                        size: 24,
                        weight: .medium,
                        design: .serif
                    )
                )
                .tracking(4)
                .foregroundStyle(gold)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)

            Text("PROCEDURAL CREATION")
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

        VStack(spacing: 12) {

            HStack {

                Text("CANVAS")

                Spacer()

                Text("METAL · HDR")
            }
            .font(
                .system(
                    size: 9,
                    design: .monospaced
                )
            )
            .tracking(2)
            .foregroundStyle(muted)

            GeometryReader { geometry in

                let canvas = snapshot.preset.size

                let scale = max(
                    0,
                    min(
                        geometry.size.width / canvas.width,
                        geometry.size.height / canvas.height
                    )
                )

                let width = canvas.width * scale
                let height = canvas.height * scale

                ZStack {

                    Rectangle()
                        .fill(Color.envoyVoid)

                    if snapshot.transparentBackground {

                        checkerboard
                            .frame(
                                width: width,
                                height: height
                            )
                    }

                    EnvoyArtworkView(
                        configuration: snapshot
                    )
                    .frame(
                        width: width,
                        height: height
                    )
                    .overlay {

                        Rectangle()
                            .strokeBorder(
                                Color.envoyBorder,
                                lineWidth: 1
                            )
                    }
                }
                .frame(
                    maxWidth: .infinity,
                    maxHeight: .infinity
                )
            }

            HStack {

                Text(snapshot.preset.resolution)

                Spacer()

                Text(
                    snapshot.transparentBackground
                        ? "PNG · RGBA"
                        : "PNG · RGB"
                )
            }
            .font(.caption2.monospaced())
            .foregroundStyle(gold)
        }
        .padding(12)
        .envoyPanel(ornamented: true)
    }

    // MARK: - Transparency Preview

    private var checkerboard: some View {

        Canvas { context, size in

            let tile: CGFloat = 12

            let columns = Int(
                ceil(size.width / tile)
            )

            let rows = Int(
                ceil(size.height / tile)
            )

            for row in 0..<rows {

                for column in 0..<columns {

                    let rect = CGRect(
                        x: CGFloat(column) * tile,
                        y: CGFloat(row) * tile,
                        width: tile,
                        height: tile
                    )

                    let color: Color =
                        (row + column).isMultiple(of: 2)

                        ? Color.envoySurface

                        : Color.envoyElevated

                    context.fill(
                        Path(rect),
                        with: .color(color)
                    )
                }
            }
        }
        .clipped()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Panel Navigation

    private var panelPicker: some View {

        HStack(spacing: 3) {

            ForEach(StudioPanel.allCases) { panel in

                EnvoyStudioTab(
                    panel.rawValue,
                    selected: selectedPanel == panel
                ) {

                    editingText = false

                    selectedPanel = panel

                    if panel == .sigil || panel == .typography {

                        renderMode = .artwork
                    }
                }
            }
        }
    }

    // MARK: - Panel Content

    private var panelContent: some View {

        VStack(spacing: 18) {

            switch selectedPanel {

            case .canvas:
                canvasControls

            case .background:
                backgroundControls

            case .sigil:
                sigilControls

            case .typography:
                typographyControls

            case .effects:
                effectControls
            }
        }
        .padding(EnvoyDesign.panelInset)
        .frame(maxWidth: .infinity)
        .envoyPanel()
    }

    // MARK: - Canvas

    private var canvasControls: some View {

        VStack(spacing: 16) {

            sectionHeader("CANVAS CONFIGURATION")

            cycleControl(
                "FORMAT",
                display: configuration.preset.rawValue,
                previous: {

                    changePreset(by: -1)
                },
                next: {

                    changePreset(by: 1)
                }
            )

            Text(configuration.preset.resolution)
                .font(.caption2.monospaced())
                .foregroundStyle(muted)

            EnvoyMenuDivider()

            HStack(spacing: 4) {

                ForEach(ArtworkRenderMode.allCases) { mode in

                    EnvoyStudioTab(
                        mode.rawValue,
                        selected: renderMode == mode
                    ) {

                        renderMode = mode
                    }
                }
            }

            if renderMode == .artwork && configuration.preset != .appIcon {

                gameToggle(
                    "TRANSPARENT",
                    value: $configuration.transparentBackground
                )
            }

            EnvoyMenuDivider()

            lookPicker

            EnvoyMenuDivider()

            seedControls
        }
    }

    // MARK: - Background Controls

    private var backgroundControls: some View {

        VStack(spacing: 16) {

            sectionHeader("SCENE CONFIGURATION")

            if !snapshot.transparentBackground {

                gameToggle(
                    "FIRE BACKGROUND",
                    value: $configuration.showBackground
                )

                ColorPicker(
                    "BASE COLOR",
                    selection: $configuration.backgroundColor,
                    supportsOpacity: false
                )
                .font(
                    .system(
                        size: 11,
                        design: .serif
                    )
                )
                .foregroundStyle(gold)

                if configuration.showBackground {

                    parameterSlider(
                        "BACKGROUND",
                        value: $configuration.backgroundIntensity,
                        range: 0...1.5
                    )
                }

            } else {

                information(
                    "Disable transparency to edit the background."
                )
            }

            EnvoyMenuDivider()

            gameToggle(
                "EMBERS",
                value: $configuration.showSparks
            )

            if configuration.showSparks {

                parameterSlider(
                    "EMBER DENSITY",
                    value: $configuration.effects.embers,
                    range: 0...2
                )
            }
        }
    }

    // MARK: - Sigil Controls

    private var sigilControls: some View {

        VStack(spacing: 16) {

            sectionHeader("SIGIL GEOMETRY")

            gameToggle(
                "SHOW SIGIL",
                value: $configuration.showLogo
            )

            if configuration.showLogo {

                parameterSlider(
                    "SCALE",
                    value: $configuration.logoScale,
                    range: 0.1...1
                )

                parameterSlider(
                    "ROTATION",
                    value: $configuration.logoRotation,
                    range: -180...180,
                    step: 1,
                    precision: 0,
                    suffix: "°"
                )

                parameterSlider(
                    "POSITION X",
                    value: $configuration.logoOffsetX,
                    range: -0.5...0.5
                )

                parameterSlider(
                    "POSITION Y",
                    value: $configuration.logoOffsetY,
                    range: -0.5...0.5
                )

                parameterSlider(
                    "HEAT DISTORTION",
                    value: $configuration.effects.distortion,
                    range: 0...1.5
                )
            }
        }
    }

    // MARK: - Typography

    private var typographyControls: some View {

        VStack(spacing: 16) {

            sectionHeader("TYPOGRAPHY")

            gameToggle(
                "SHOW TITLE",
                value: $configuration.showTitle
            )

            if configuration.showTitle {

                gameToggle(
                    "TITLE GLOW",
                    value: $configuration.titleGlow
                )

                TextField(
                    "Artwork Title",
                    text: $configuration.title
                )
                .font(
                    .system(
                        size: 16,
                        design: .serif
                    )
                )
                .foregroundStyle(gold)
                .multilineTextAlignment(.center)
                .textFieldStyle(.plain)
                .focused($editingText)
                .padding(EnvoyDesign.panelInset)
                .background {

                    Rectangle()
                        .fill(Color.envoyElevated)
                }
                .overlay {

                    Rectangle()
                        .strokeBorder(
                            gold.opacity(0.25),
                            lineWidth: 1
                        )
                }
                .submitLabel(.done)
                .onSubmit {

                    editingText = false
                }

                parameterSlider(
                    "TEXT SIZE",
                    value: $configuration.titleScale,
                    range: 0.02...0.15,
                    step: 0.001,
                    precision: 3
                )

                parameterSlider(
                    "HEAT",
                    value: $configuration.titleHeat,
                    range: -0.3...0.5
                )

                parameterSlider(
                    "DISTORTION",
                    value: $configuration.titleDistortion,
                    range: 0...0.5
                )
            }
        }
    }

    // MARK: - Effect Controls

    private var effectControls: some View {

        VStack(spacing: 16) {

            sectionHeader("MATERIAL SYNTHESIS")

            lookPicker

            EnvoyMenuDivider()

            LazyVGrid(
                columns: Array(
                    repeating: GridItem(
                        .flexible(),
                        spacing: 4
                    ),
                    count: 3
                ),
                spacing: 4
            ) {

                ForEach(EffectPanel.allCases) { panel in

                    EnvoyStudioTab(
                        panel.rawValue,
                        selected: effectPanel == panel
                    ) {

                        effectPanel = panel
                    }
                }
            }

            effects
        }
    }

    // MARK: - Effects

    @ViewBuilder
    private var effects: some View {

        let settings = $configuration.effects

        switch effectPanel {

        case .grade:

            parameterSlider(
                "EXPOSURE",
                value: settings.exposure,
                range: -2...2
            )

            parameterSlider(
                "CONTRAST",
                value: settings.contrast,
                range: 0.5...1.6
            )

            parameterSlider(
                "SATURATION",
                value: settings.saturation,
                range: 0...2
            )

            parameterSlider(
                "FILM GRAIN",
                value: settings.grain,
                range: 0...0.1,
                step: 0.001,
                precision: 3
            )

            parameterSlider(
                "VIGNETTE",
                value: settings.vignette,
                range: 0...1
            )

        case .fire:

            parameterSlider(
                "TEMPERATURE",
                value: settings.temperature,
                range: 0...1
            )

            parameterSlider(
                "FIRE INTENSITY",
                value: settings.intensity,
                range: 0...3
            )

            if hasFlameGeometry {

                parameterSlider(
                    "DENSITY",
                    value: settings.density,
                    range: 0...2
                )

                parameterSlider(
                    "CORE BRIGHTNESS",
                    value: settings.core,
                    range: 0...2.5
                )

                parameterSlider(
                    "FILAMENTS",
                    value: settings.filaments,
                    range: 0...2
                )
            }

        case .edges:

            if hasFlameGeometry {

                parameterSlider(
                    "LENGTH",
                    value: settings.length,
                    range: 0...2
                )

                parameterSlider(
                    "THICKNESS",
                    value: settings.thickness,
                    range: 0.2...2
                )

                parameterSlider(
                    "TURBULENCE",
                    value: settings.turbulence,
                    range: 0...2
                )

                parameterSlider(
                    "EDGE STRENGTH",
                    value: settings.edge,
                    range: 0...2
                )

                parameterSlider(
                    "FLAME DETAIL",
                    value: settings.detail,
                    range: 0...2
                )

            } else {

                information(
                    "Enable the sigil or title to adjust flame edges."
                )
            }

        case .rock:

            if snapshot.showBackground && !snapshot.transparentBackground {

                parameterSlider(
                    "ROUGHNESS",
                    value: settings.roughness,
                    range: 0...2
                )

                parameterSlider(
                    "ROCK DETAIL",
                    value: settings.rockDetail,
                    range: 0...2
                )

                parameterSlider(
                    "ILLUMINATION",
                    value: settings.illumination,
                    range: 0...2.5
                )

            } else {

                information(
                    "Enable an opaque fire background."
                )
            }

        case .bloom:

            parameterSlider(
                "BLOOM INTENSITY",
                value: settings.bloom,
                range: 0...1.5
            )

            if configuration.effects.bloom > 0 {

                parameterSlider(
                    "RADIUS",
                    value: settings.radius,
                    range: 0.1...2.5
                )

                parameterSlider(
                    "THRESHOLD",
                    value: settings.threshold,
                    range: 0...3
                )
            }

        case .air:

            if snapshot.showBackground && !snapshot.transparentBackground {

                parameterSlider(
                    "SMOKE DENSITY",
                    value: settings.smoke,
                    range: 0...2
                )

                parameterSlider(
                    "LIGHT SCATTERING",
                    value: settings.scattering,
                    range: 0...2
                )
            }

            gameToggle(
                "EMBERS",
                value: $configuration.showSparks
            )

            if configuration.showSparks {

                parameterSlider(
                    "EMBER DENSITY",
                    value: settings.embers,
                    range: 0...2
                )
            }
        }
    }

    // MARK: - Material Selection

    private var lookPicker: some View {

        VStack(spacing: 10) {

            cycleControl(
                "MATERIAL",
                display: configuration.look.rawValue,
                previous: {

                    changeLook(by: -1)
                },
                next: {

                    changeLook(by: 1)
                }
            )

            if configuration.effects != configuration.look.settings {

                Text("CUSTOM MATERIAL")
                    .font(.system(size: 9))
                    .tracking(2)
                    .foregroundStyle(gold)

                Button {

                    configuration.effects =
                        configuration.look.settings

                } label: {

                    Text("RESTORE MATERIAL")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(EnvoyMenuButtonStyle())
            }
        }
    }

    private func changeLook(by offset: Int) {

        let looks = ArtworkLook.allCases

        guard !looks.isEmpty else { return }

        let current =
            looks.firstIndex(
                of: configuration.look
            ) ?? 0

        let next = (current + offset + looks.count) % looks.count

        configuration.look = looks[next]
        configuration.effects = looks[next].settings
    }

    private func changePreset(by offset: Int) {

        let presets = ArtworkPreset.allCases

        guard !presets.isEmpty else { return }

        let current =
            presets.firstIndex(
                of: configuration.preset
            ) ?? 0

        let next = (current + offset + presets.count) % presets.count

        configuration.preset = presets[next]

        if configuration.preset == .appIcon {

            configuration.transparentBackground = false
        }
    }

    // MARK: - Seed Controls

    private var seedControls: some View {

        VStack(spacing: 12) {

            sectionLabel("GENERATION SEED")

            HStack {

                EnvoyArrowButton(
                    symbol: "minus",
                    label: "Decrease seed"
                ) {

                    configuration.seed = max(
                        0,
                        configuration.seed - 1
                    )
                }

                TextField(
                    "Seed",
                    value: $configuration.seed,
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
                .focused($editingText)
                .frame(maxWidth: .infinity)
                .onChange(
                    of: configuration.seed
                ) { _, value in

                    configuration.seed = min(
                        99999,
                        max(0, value)
                    )
                }

                EnvoyArrowButton(
                    symbol: "plus",
                    label: "Increase seed"
                ) {

                    configuration.seed = min(
                        99999,
                        configuration.seed + 1
                    )
                }
            }

            Button {

                editingText = false

                configuration.seed = Int.random(
                    in: 0...99999
                )

            } label: {

                Text("RANDOM SEED")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(EnvoyMenuButtonStyle())
        }
    }

    // MARK: - Parameter Slider

    private func parameterSlider(
        _ title: String,
        value: Binding<Double>,
        range: ClosedRange<Double>,
        step: Double = 0.01,
        precision: Int = 2,
        suffix: String = ""
    ) -> some View {

        VStack(spacing: 4) {

            HStack {

                sectionLabel(title)

                Spacer()

                Text(
                    value.wrappedValue.formatted(
                        .number.precision(
                            .fractionLength(precision)
                        )
                    ) + suffix
                )
                .font(.caption.monospacedDigit())
                .foregroundStyle(gold)
            }

            EnvoyForgeSlider(
                value: value,
                range: range,
                step: step,
                title: title
            )
        }
    }

    // MARK: - Game Toggle

    private func gameToggle(
        _ title: String,
        value: Binding<Bool>
    ) -> some View {

        HStack {

            sectionLabel(title)

            Spacer()

            Button {

                value.wrappedValue.toggle()

            } label: {

                HStack(spacing: 12) {

                    Image(systemName: "chevron.left")

                    Text(
                        value.wrappedValue
                            ? "ON"
                            : "OFF"
                    )
                    .frame(minWidth: 36)

                    Image(systemName: "chevron.right")
                }
                .font(
                    .system(
                        size: 12,
                        design: .serif
                    )
                )
                .foregroundStyle(
                    value.wrappedValue ? gold : muted
                )
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(title)
            .accessibilityValue(
                value.wrappedValue ? "On" : "Off"
            )
        }
    }

    // MARK: - Cycle Control

    private func cycleControl(
        _ title: String,
        display: String,
        previous: @escaping @MainActor () -> Void,
        next: @escaping @MainActor () -> Void
    ) -> some View {

        VStack(spacing: 8) {

            sectionLabel(title)

            HStack(spacing: 8) {

                EnvoyArrowButton(
                    symbol: "chevron.left",
                    label: "Previous \(title)",
                    action: previous
                )

                Text(display.uppercased())
                    .font(
                        .system(
                            size: 13,
                            weight: .medium,
                            design: .serif
                        )
                    )
                    .tracking(2)
                    .foregroundStyle(gold)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.65)
                    .frame(maxWidth: .infinity)

                EnvoyArrowButton(
                    symbol: "chevron.right",
                    label: "Next \(title)",
                    action: next
                )
            }
        }
    }

    // MARK: - Section Components

    private func sectionHeader(
        _ title: String
    ) -> some View {

        VStack(spacing: 10) {

            Text(title)
                .font(
                    .system(
                        size: 12,
                        weight: .medium,
                        design: .serif
                    )
                )
                .tracking(3)
                .foregroundStyle(gold)

            EnvoyMenuDivider()
        }
        .frame(maxWidth: .infinity)
    }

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
            .tracking(1.5)
            .foregroundStyle(muted)
    }

    private func information(
        _ message: String
    ) -> some View {

        HStack(spacing: 10) {

            Image(systemName: "diamond")
                .foregroundStyle(gold)

            Text(message)
                .font(.caption)
                .foregroundStyle(muted)

            Spacer(minLength: 0)
        }
        .padding(12)
        .background {

            Rectangle()
                .fill(Color.envoySurface)
        }
    }

    // MARK: - Prepare Artwork

    private func prepareArtwork() async {

        guard !isExporting else { return }

        isExporting = true
        artworkURL = nil

        defer {
            isExporting = false
        }

        let config = snapshot
        let mode = renderMode

        do {

            let data = try await MetalArtworkRenderer.shared.png(config)

            let directory = FileManager.default
                .temporaryDirectory
                .appendingPathComponent(
                    UUID().uuidString,
                    isDirectory: true
                )

            try FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: true
            )

            let filename =
                "EOA-\(config.preset.rawValue)-\(mode.rawValue)-\(config.seed).png"

            let url = directory.appendingPathComponent(filename)

            try data.write(to: url, options: .atomic)

            guard config == snapshot, mode == renderMode else {
                return
            }

            artworkURL = url

        } catch {

            errorMessage = error.localizedDescription
            showError = true
        }
    }

    // MARK: - Reset

    private func reset() {

        editingText = false

        configuration = ArtworkConfiguration()

        selectedPanel = .canvas

        effectPanel = .grade

        renderMode = .artwork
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

    EnvoyOfAboveStudio()
}

#Preview("Landscape", traits: .landscapeLeft) {

    EnvoyOfAboveStudio()
}
