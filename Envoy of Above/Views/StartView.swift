//
//  StartView.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 15.12.26.
//

import SwiftUI

struct StartView: View {

    // MARK: - Environment

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    @Environment(\.scenePhase)
    private var scenePhase

    // MARK: - Audio Settings

    @AppStorage("menuMusicEnabled")
    private var musicEnabled = true

    @AppStorage("menuMusicVolume")
    private var musicVolume = 0.5

    @AppStorage("menuMusicLook")
    private var musicLook: EnvoyAudioLook = .cinematic

    // MARK: - State

    @State private var revealed = false
    @State private var pulse = false
    @State private var isVisible = false
    @State private var activeMenu: GameMenu?

    private enum GameMenu: Equatable {

        case audio

        case engine
    }

    @State private var activeTool: DeveloperTool?

    // MARK: - Configuration

    private let material: ArtworkLook = .original
    private let audio = EnvoyAudioEngine.shared

    // MARK: - Body

    var body: some View {

        GeometryReader { geometry in

            ZStack {

                Color.black
                    .ignoresSafeArea()

                background

                cinematicLighting

                titleScreen(size: geometry.size)
                    .allowsHitTesting(activeMenu == nil)
                    .accessibilityHidden(activeMenu != nil)

                if let menu = activeMenu {

                    menuOverlay(menu)
                        .transition(.opacity)
                        .zIndex(100)
                }
            }
        }
        .preferredColorScheme(.dark)

        .sheet(
            item: $activeTool,
            onDismiss: resumeMenuMusic
        ) { tool in

            developerDestination(tool)
        }

        .onAppear {

            isVisible = true

            reveal()
            resumeMenuMusic()
        }
        .onDisappear {

            isVisible = false

            audio.stop()
        }
        .onChange(of: scenePhase) { _, phase in

            switch phase {

            case .active:
                resumeMenuMusic()

            case .background:
                audio.stop()

            default:
                break
            }
        }
        .onChange(of: musicEnabled) { _, _ in

            resumeMenuMusic()
        }
        .onChange(of: musicVolume) { _, volume in

            audio.setVolume(
                Float(min(1, max(0, volume)))
            )
        }
        .onChange(of: musicLook) { _, _ in

            resumeMenuMusic()
        }
        .onChange(of: reduceMotion) { _, reduced in

            updatePulse(reduced: reduced)
        }
    }

    // MARK: - Title Screen

    private func titleScreen(
        size: CGSize
    ) -> some View {

        ZStack {

            if size.width > size.height {

                landscapeLayout(size: size)

            } else {

                portraitLayout(size: size)
            }
        }
        .overlay(alignment: .top) {

            topNavigation
                .padding(.horizontal, 16)
                .padding(.top, 4)
        }
    }

    private var topNavigation: some View {

        HStack {

            gameNavigationButton(
                "ENGINE",
                symbol: "diamond"
            ) {

                openMenu(.engine)
            }

            Spacer()

            gameNavigationButton(
                "AUDIO",
                symbol: musicEnabled
                    ? "speaker.wave.2"
                    : "speaker.slash"
            ) {

                openMenu(.audio)
            }
        }
        .opacity(revealed ? 1 : 0)
        .disabled(!revealed)
    }

    // MARK: - Navigation Button

    private func gameNavigationButton(
        _ title: String,
        symbol: String,
        action: @escaping @MainActor () -> Void
    ) -> some View {

        Button(action: action) {

            VStack(spacing: 5) {

                HStack(spacing: 8) {

                    Image(systemName: symbol)
                        .font(.system(size: 10))
                        .accessibilityHidden(true)

                    Text(title)
                        .font(
                            .system(
                                size: 10,
                                weight: .medium,
                                design: .serif
                            )
                        )
                        .tracking(3)
                }

                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [
                                .clear,
                                EnvoyMenuTheme.gold.opacity(0.6),
                                .clear,
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(height: 1)
            }
            .foregroundStyle(EnvoyMenuTheme.gold)
            .padding(.horizontal, 12)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(EnvoyButtonStyle())
        .accessibilityLabel(title)
    }

    // MARK: - Menu Overlay

    private func menuOverlay(
        _ menu: GameMenu
    ) -> some View {

        GeometryReader { geometry in

            ZStack {

                Color.black
                    .opacity(0.85)
                    .ignoresSafeArea()
                    .onTapGesture {

                        closeMenu()
                    }
                    .accessibilityHidden(true)

                ScrollView {

                    menuContent(menu)
                        .padding(24)
                        .frame(maxWidth: .infinity)
                        .frame(
                            minHeight: geometry.size.height
                        )
                }
                .scrollBounceBehavior(.basedOnSize)
                .scrollIndicators(.hidden)
            }
        }
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) {

            closeMenu()
        }
    }

    @ViewBuilder
    private func menuContent(
        _ menu: GameMenu
    ) -> some View {

        switch menu {

        case .audio:

            EnvoyAudioMenu(
                musicEnabled: $musicEnabled,
                musicVolume: $musicVolume,
                musicLook: $musicLook,
                onClose: closeMenu
            )

        case .engine:

            engineMenu

        }
    }

    // MARK: - Menu Navigation

    private func openMenu(
        _ menu: GameMenu
    ) {

        withAnimation(
            reduceMotion
                ? nil
                : .easeInOut(duration: 0.22)
        ) {

            activeMenu = menu
        }
    }

    private func closeMenu() {

        withAnimation(
            reduceMotion
                ? nil
                : .easeInOut(duration: 0.22)
        ) {

            activeMenu = nil
        }
    }

    // MARK: - Background

    private var background: some View {

        EnvoyFireBackground(
            intensity: 0.75,
            sparks: true
        )
        .opacity(revealed ? 1 : 0)
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Cinematic Lighting

    private var cinematicLighting: some View {

        GeometryReader { geometry in

            ZStack {

                RadialGradient(
                    colors: [
                        .clear,
                        .black.opacity(0.25),
                        .black.opacity(0.85),
                    ],
                    center: .center,
                    startRadius: geometry.size.width * 0.15,
                    endRadius: max(
                        geometry.size.width,
                        geometry.size.height
                    ) * 0.72
                )

                LinearGradient(
                    stops: [
                        .init(
                            color: .black.opacity(0.85),
                            location: 0
                        ),
                        .init(
                            color: .clear,
                            location: 0.30
                        ),
                        .init(
                            color: .clear,
                            location: 0.65
                        ),
                        .init(
                            color: .black.opacity(0.95),
                            location: 1
                        ),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Portrait Layout

    private func portraitLayout(size: CGSize) -> some View {

        let logoSize = min(
            size.width * 0.90,
            size.height * 0.40,
            480
        )

        return VStack(spacing: 0) {

            Spacer(minLength: 44)

            VStack(spacing: 0) {

                logo(size: logoSize)

                gameTitle
                    .frame(
                        height: min(
                            110,
                            size.height * 0.14
                        )
                    )

                ornament

                subtitle
                    .padding(.top, 16)
            }

            Spacer(minLength: 16)

            startButton

            Spacer(minLength: 16)

            footer
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity
        )
    }

    // MARK: - Landscape Layout

    private func landscapeLayout(size: CGSize) -> some View {

        let logoSize = min(
            size.width * 0.43,
            size.height * 0.85,
            520
        )

        return HStack(spacing: 24) {

            logo(size: logoSize)
                .frame(maxWidth: .infinity)

            VStack(spacing: 6) {

                Spacer(minLength: 8)

                gameTitle
                    .frame(
                        height: min(
                            90,
                            size.height * 0.26
                        )
                    )

                ornament

                subtitle

                Spacer(minLength: 8)

                startButton

                Spacer(minLength: 8)

                footer
            }
            .frame(maxWidth: .infinity)
        }
        .padding(.horizontal, 32)
        .padding(.vertical, 12)
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity
        )
    }

    // MARK: - Sigil

    private func logo(size: CGFloat) -> some View {

        EnvoyFireLogo(
            look: material,
            scale: 0.85,
            rotation: 15,
            seed: 128
        )
        .frame(width: size, height: size)
        .scaleEffect(
            revealed || reduceMotion ? 1 : 0.92
        )
        .opacity(revealed ? 1 : 0)
        .accessibilityHidden(true)
    }

    // MARK: - Game Title

    private var gameTitle: some View {

        EnvoyFireText(
            title: "ENVOY OF ABOVE",
            look: material,
            scale: 0.65,
            heat: 0.12,
            distortion: 0.15,
            seed: 42
        )
        .frame(maxWidth: 560)
        .opacity(revealed ? 1 : 0)
        .offset(
            y: revealed || reduceMotion ? 0 : 12
        )
        .accessibilityAddTraits(.isHeader)
    }

    // MARK: - Subtitle

    private var subtitle: some View {

        Text("BOUND BY A PACT")
            .font(
                .system(
                    size: 10,
                    weight: .medium,
                    design: .serif
                )
            )
            .tracking(5)
            .foregroundStyle(
                Color(
                    red: 0.75,
                    green: 0.57,
                    blue: 0.38
                )
            )
            .opacity(revealed ? 0.8 : 0)
    }

    // MARK: - Ornament

    private var ornament: some View {

        HStack(spacing: 14) {

            ornamentLine

            Rectangle()
                .fill(.orange.opacity(0.8))
                .frame(width: 5, height: 5)
                .rotationEffect(.degrees(45))

            ornamentLine
        }
        .frame(maxWidth: 220)
        .opacity(revealed ? 1 : 0)
        .accessibilityHidden(true)
    }

    private var ornamentLine: some View {

        Rectangle()
            .fill(
                LinearGradient(
                    colors: [
                        .clear,
                        .orange.opacity(0.55),
                        .clear,
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .frame(height: 1)
    }

    // MARK: - Start Button

    private var startButton: some View {

        Button(action: startGame) {

            VStack(spacing: 0) {

                EnvoyFireText(
                    title: "PRESS TO START",
                    look: material,
                    scale: 0.40,
                    heat: 0.08,
                    distortion: 0.03,
                    seed: 64
                )
                .frame(width: 250, height: 64)
                .accessibilityHidden(true)

                ornamentLine
                    .frame(width: 100)
            }
            .opacity(
                reduceMotion ? 1 : (pulse ? 1 : 0.55)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(EnvoyButtonStyle())
        .opacity(revealed ? 1 : 0)
        .disabled(!revealed)
        .accessibilityLabel("Start game")
    }

    private func startGame() {

        // TODO: Navigate to the main game.

        print("Game started")
    }

    // MARK: - Cinematic Reveal

    private func reveal() {

        guard !revealed else { return }

        if reduceMotion {

            revealed = true
            pulse = true

        } else {

            withAnimation(
                .easeOut(duration: 1.8)
            ) {
                revealed = true
            }

            updatePulse(reduced: false)
        }
    }

    private func updatePulse(reduced: Bool) {

        if reduced {

            withAnimation(nil) {
                pulse = true
            }

        } else {

            withAnimation(nil) {
                pulse = false
            }

            withAnimation(
                .easeInOut(duration: 2.2)
                    .repeatForever(autoreverses: true)
            ) {
                pulse = true
            }
        }
    }

    // MARK: - Audio Lifecycle

    private func resumeMenuMusic() {

        guard isVisible else { return }

        guard scenePhase == .active else { return }

        guard activeTool == nil else { return }

        guard musicEnabled else {

            audio.stop()
            return
        }

        audio.setVolume(
            Float(min(1, max(0, musicVolume)))
        )

        audio.setReverb(12)

        let alreadyActive =
            audio.currentFusion == nil && audio.currentLook == musicLook
            && audio.currentSeed == 42 && audio.songBars == 16
            && audio.loopEnabled && (audio.isPlaying || audio.isRendering)

        guard !alreadyActive else { return }

        audio.start(
            look: musicLook,
            seed: 42,
            bars: 16,
            loop: true
        )
    }

    // MARK: - Developer Tools

    private enum DeveloperTool: String,
        CaseIterable,
        Identifiable
    {

        case artwork = "Artwork Studio"
        case material = "Material Lab"
        case audio = "Audio Studio"

        var id: String { rawValue }

        var symbol: String {

            switch self {

            case .artwork:
                "paintpalette"

            case .material:
                "flame"

            case .audio:
                "waveform"
            }
        }

        var subtitle: String {

            switch self {

            case .artwork:
                "Procedural graphics"

            case .material:
                "Material synthesis"

            case .audio:
                "Procedural sound"
            }
        }
    }

    // MARK: - Engine Menu

    private var engineMenu: some View {

        EnvoyGameMenu(
            title: "Engine",
            subtitle: "Creative Tools",
            onClose: closeMenu
        ) {

            VStack(spacing: 12) {

                ForEach(DeveloperTool.allCases) { tool in

                    engineToolButton(tool)
                }
            }
        }
    }

    private func engineToolButton(
        _ tool: DeveloperTool
    ) -> some View {

        Button {

            openDeveloperTool(tool)

        } label: {

            HStack(spacing: 14) {

                Image(systemName: tool.symbol)
                    .font(
                        .system(
                            size: 20,
                            weight: .light
                        )
                    )
                    .frame(width: 30)
                    .foregroundStyle(EnvoyMenuTheme.gold)

                VStack(alignment: .leading, spacing: 6) {

                    Text(tool.rawValue.uppercased())
                        .font(
                            .system(
                                size: 12,
                                weight: .medium,
                                design: .serif
                            )
                        )
                        .tracking(2)
                        .foregroundStyle(EnvoyMenuTheme.gold)

                    Text(tool.subtitle)
                        .font(.caption2)
                        .foregroundStyle(EnvoyMenuTheme.muted)
                }

                Spacer(minLength: 4)

                Image(systemName: "chevron.right")
                    .font(.system(size: 10))
                    .foregroundStyle(EnvoyMenuTheme.gold)
            }
            .padding(14)
            .frame(minHeight: 60)
            .background {

                Rectangle()
                    .fill(
                        EnvoyMenuTheme.gold.opacity(0.035)
                    )
            }
            .overlay {

                Rectangle()
                    .strokeBorder(
                        EnvoyMenuTheme.gold.opacity(0.2),
                        lineWidth: 1
                    )
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(EnvoyButtonStyle())
        .accessibilityElement(children: .combine)
    }

    private func openDeveloperTool(
        _ tool: DeveloperTool
    ) {

        closeMenu()

        audio.stop()

        activeTool = tool
    }

    // MARK: - Developer Destination

    @ViewBuilder
    private func developerDestination(
        _ tool: DeveloperTool
    ) -> some View {

        switch tool {

        case .artwork:
            EnvoyOfAboveStudio()

        case .material:
            EnvoyLogoPreview()

        case .audio:
            EnvoyAudioStudio()
        }
    }

    // MARK: - Footer

    private var footer: some View {

        VStack(spacing: 6) {

            Text("POWERED BY ENVOY ENGINE")
                .font(
                    .system(
                        size: 9,
                        weight: .medium
                    )
                )
                .tracking(3)

            Text("VERSION \(appVersion)")
                .font(
                    .system(
                        size: 9,
                        design: .monospaced
                    )
                )
                .tracking(2)
        }
        .foregroundStyle(.white.opacity(0.3))
        .opacity(revealed ? 1 : 0)
    }

    private var appVersion: String {

        Bundle.main.object(
            forInfoDictionaryKey:
                "CFBundleShortVersionString"
        ) as? String ?? "1.0"
    }
}

// MARK: - Button Style

struct EnvoyButtonStyle: ButtonStyle {

    func makeBody(
        configuration: Configuration
    ) -> some View {

        configuration.label
            .opacity(
                configuration.isPressed ? 0.4 : 1
            )
    }
}

// MARK: - Previews

#Preview("Portrait") {
    StartView()
}

#Preview("Landscape", traits: .landscapeLeft) {
    StartView()
}
