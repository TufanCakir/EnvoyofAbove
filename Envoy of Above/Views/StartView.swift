//
//  StartView.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 15.12.26.
//

import SwiftUI

struct StartView: View {
    // MARK: - Dependencies
    let music: GameMusic
    // MARK: - Environment
    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion
    @Environment(\.scenePhase)
    private var scenePhase
    // MARK: - State
    @State private var revealed = false
    @State private var activeMenu: GameMenu?
    @State private var activeTool: DeveloperTool?
    @State private var showGame = false
    // MARK: - Configuration
    @AppStorage("envoy.backgroundLook")
    private var backgroundLook: ArtworkLook = .original
    private var material: ArtworkLook {
        backgroundLook
    }
    private static let appVersion =
        Bundle.main.object(
            forInfoDictionaryKey: "CFBundleShortVersionString"
        ) as? String ?? "1.0"
    private enum GameMenu {
        case settings
        case engine
        case appearance
    }
    private var isTitleActive: Bool {
        scenePhase == .active && activeMenu == nil && activeTool == nil
            && !showGame
    }
    // MARK: - Body
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Color.black
                    .ignoresSafeArea()
                background
                cinematicLighting
                startSurface
                titleScreen(size: geometry.size)
                    .allowsHitTesting(
                        isTitleActive && revealed
                    )
                    .accessibilityHidden(activeMenu != nil)
                if let menu = activeMenu {
                    menuContent(menu)
                        .transition(.opacity)
                        .zIndex(10)
                }
            }
        }
        .preferredColorScheme(.dark)
        .sheet(item: $activeTool) { tool in
            developerDestination(tool)
        }
        .fullScreenCover(isPresented: $showGame) {
            CharacterRoster()
        }
        .onAppear(perform: reveal)
    }
    // MARK: - Title Screen
    private func titleScreen(size: CGSize) -> some View {
        VStack(spacing: 0) {
            topNavigation
            Group {
                if size.width > size.height {
                    landscapeLayout(size: size)
                } else {
                    portraitLayout(size: size)
                }
            }
            .frame(
                maxWidth: .infinity,
                maxHeight: .infinity
            )
            .allowsHitTesting(false)
            footer
                .allowsHitTesting(false)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
    }
    // MARK: - Navigation
    private var topNavigation: some View {
        HStack(spacing: 16) {
            navigationButton(
                title: "ENGINE",
                icon: .engine
            ) {
                openMenu(.engine)
            }
            Spacer(minLength: 0)
            appearancePicker
            navigationButton(
                title: "Soundtrack",
                icon: .soundtrack
            ) {
                activeTool = .audio
            }
            Button {
                openMenu(.settings)
            } label: {
                GameIcon(id: GameJSON.settings.rawValue)
                    .frame(width: 28, height: 28)
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(EnvoyButtonStyle())
            .accessibilityLabel("Settings")
        }
        .opacity(revealed ? 1 : 0)
    }
    private func navigationButton(
        title: LocalizedStringKey,
        icon: GameJSON,
        action: @escaping @MainActor () -> Void
    ) -> some View {
        Button(action: action) {
            GameIcon(id: icon.rawValue)
                .frame(width: 28, height: 28)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(EnvoyButtonStyle())
        .accessibilityLabel(title)
    }
    private var appearancePicker: some View {
        navigationButton(
            title: "Appearance",
            icon: .appearance
        ) {
            openMenu(.appearance)
        }
    }

    // MARK: - Background
    private var background: some View {
        EnvoyFireBackground(
            intensity: 0.85,
            sparks: true,
            look: backgroundLook
        )
        .opacity(revealed ? 1 : 0)
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
    // MARK: - Cinematic Lighting
    private var cinematicLighting: some View {
        ZStack {
            RadialGradient(
                colors: [
                    .clear,
                    .black.opacity(0.25),
                    .black.opacity(0.85),
                ],
                center: .center,
                startRadius: 40,
                endRadius: 480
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
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
    // MARK: - Portrait
    private func portraitLayout(size: CGSize) -> some View {
        let logoSize = min(
            size.width * 0.85,
            size.height * 0.36,
            480
        )
        return VStack(spacing: 12) {
            Spacer(minLength: 0)
            logo(size: logoSize)
            titleGroup
                .frame(maxWidth: 560)
            Spacer(minLength: 16)
            startButton
            Spacer(minLength: 0)
        }
    }
    // MARK: - Landscape
    private func landscapeLayout(size: CGSize) -> some View {
        let logoSize = min(
            size.width * 0.42,
            size.height * 0.65,
            480
        )
        return HStack(spacing: 24) {
            logo(size: logoSize)
                .frame(maxWidth: .infinity)
            VStack(spacing: 16) {
                Spacer(minLength: 0)
                titleGroup
                startButton
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity)
        }
    }
    // MARK: - Logo
    private func logo(size: CGFloat) -> some View {
        EnvoyFireLogo(
            look: material,
            scale: 0.85,
            rotation: 15,
            seed: 128
        )
        .frame(width: size, height: size)
        .scaleEffect(
            revealed || reduceMotion ? 1 : 0.94
        )
        .opacity(revealed ? 1 : 0)
        .accessibilityHidden(true)
    }
    // MARK: - Title
    private var titleGroup: some View {
        VStack(spacing: 12) {
            gameTitle
            ornament
            Text("BOUND BY A PACT")
                .font(
                    .system(
                        .caption2,
                        design: .serif,
                        weight: .medium
                    )
                )
                .tracking(4)
                .foregroundStyle(
                    EnvoyMenuTheme.gold.opacity(0.8)
                )
        }
        .opacity(revealed ? 1 : 0)
    }
    private var gameTitle: some View {
        EnvoyFireText(
            title: "ENVOY OF ABOVE",
            look: material,
            scale: 0.65,
            heat: 0.12,
            distortion: 0.15,
            seed: 42
        )
        .frame(height: 76)
        .frame(maxWidth: 560)
        .accessibilityLabel("Envoy of Above")
        .accessibilityAddTraits(.isHeader)
    }
    // MARK: - Ornament
    private var ornament: some View {
        HStack(spacing: 14) {
            ornamentLine
            Rectangle()
                .fill(EnvoyMenuTheme.gold)
                .frame(width: 5, height: 5)
                .rotationEffect(.degrees(45))
            ornamentLine
        }
        .frame(maxWidth: 220)
        .accessibilityHidden(true)
    }
    private var ornamentLine: some View {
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
    // MARK: - Start Button
    private var startSurface: some View {
        Button(action: startGame) {
            Color.clear
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .ignoresSafeArea()
        .disabled(!revealed || !isTitleActive)
        .allowsHitTesting(revealed && isTitleActive)
        .accessibilityLabel("Start game")
    }
    private func startGame() {
        guard revealed, isTitleActive else { return }
        showGame = true
    }
    private var startButton: some View {
        TimelineView(
            AnimationTimelineSchedule(
                minimumInterval: 1.0 / 30.0,
                paused: reduceMotion || !isTitleActive
            )
        ) { context in
            VStack(spacing: 0) {
                EnvoyFireText(
                    title: "PRESS TO START",
                    look: material,
                    scale: 0.40,
                    heat: 0.08,
                    distortion: 0.03,
                    seed: 64
                )
                .frame(width: 250, height: 56)
                ornamentLine
                    .frame(width: 100)
            }
            .opacity(
                pulseOpacity(at: context.date)
            )
        }
        .frame(minHeight: 44)
        .opacity(revealed ? 1 : 0)
        .accessibilityHidden(true)
    }
    private func pulseOpacity(at date: Date) -> Double {
        guard !reduceMotion, isTitleActive else {
            return 1
        }
        let phase =
            date.timeIntervalSinceReferenceDate
            .truncatingRemainder(dividingBy: 4.4)
        return 0.8 + sin(phase * 2 * .pi / 4.4) * 0.2
    }
    // MARK: - Reveal
    private func reveal() {
        guard !revealed else { return }
        withAnimation(
            reduceMotion
                ? nil
                : .easeOut(duration: 1.2)
        ) {
            revealed = true
        }
    }
    // MARK: - Menu
    private func openMenu(_ menu: GameMenu) {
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

    @ViewBuilder
    private func menuContent(
        _ menu: GameMenu
    ) -> some View {
        switch menu {
        case .settings:
            SettingsView(
                music: music,
                onClose: closeMenu
            )

        case .engine:
            engineOverlay

        case .appearance:
            appearanceOverlay
        }
    }

    private var appearanceOverlay: some View {
        GeometryReader { geometry in
            ZStack {
                Color.black
                    .opacity(0.88)
                    .ignoresSafeArea()
                    .onTapGesture(perform: closeMenu)
                    .accessibilityHidden(true)

                ScrollView {
                    EnvoyGameMenu(
                        title: "Appearance",
                        subtitle: "Choose your atmosphere",
                        onClose: closeMenu
                    ) {
                        EnvoyAppearanceView(
                            selection: $backgroundLook
                        )
                    }
                    .padding(24)
                    .frame(maxWidth: 620)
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
    // MARK: - Engine Overlay
    private var engineOverlay: some View {
        GeometryReader { geometry in
            ZStack {
                Color.black
                    .opacity(0.88)
                    .ignoresSafeArea()
                    .onTapGesture(perform: closeMenu)
                    .accessibilityHidden(true)
                ScrollView {
                    engineMenu
                        .padding(24)
                        .frame(maxWidth: 560)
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
    // MARK: - Developer Tools
    private enum DeveloperTool:
        String,
        CaseIterable,
        Identifiable
    {
        case audio = "Soundtrack"
        case artwork = "Artwork Studio"
        case icons = "Icon Studio"
        case material = "Material Lab"
        case intelligence = "Intelligence Lab"
        var id: String { rawValue }
        var icon: GameJSON {
            switch self {
            case .audio: .soundtrack
            case .artwork: .artwork
            case .icons: .iconStudio
            case .material: .materialLab
            case .intelligence: .intelligence
            }
        }
        var subtitle: String {
            switch self {
            case .audio:
                "Original game soundtrack"
            case .artwork:
                "Procedural graphics"
            case .icons:
                "Vector game icons"
            case .material:
                "Material synthesis"
            case .intelligence:
                "Foundation Models & Tool Calling"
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
            VStack(spacing: 0) {
                ForEach(
                    DeveloperTool.allCases.filter {
                        $0 != .audio
                    }
                ) { tool in
                    engineToolButton(tool)
                    Divider()
                        .overlay(
                            EnvoyMenuTheme.gold.opacity(0.12)
                        )
                }
            }
        }
    }
    private func engineToolButton(
        _ tool: DeveloperTool
    ) -> some View {
        Button {
            closeMenu()
            activeTool = tool
        } label: {
            HStack(spacing: 14) {
                GameIcon(id: tool.icon.rawValue)
                    .frame(width: 28, height: 28)
                    .frame(width: 32)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 5) {
                    Text(tool.rawValue)
                        .font(
                            .system(
                                .subheadline,
                                design: .serif,
                                weight: .medium
                            )
                        )
                        .foregroundStyle(
                            EnvoyMenuTheme.gold
                        )
                    Text(tool.subtitle)
                        .font(.caption)
                        .foregroundStyle(
                            EnvoyMenuTheme.muted
                        )
                }
                Spacer(minLength: 8)
                GameIcon(id: GameJSON.chevronRight.rawValue)
                    .frame(width: 14, height: 14)
                    .opacity(0.8)
                    .accessibilityHidden(true)
            }
            .padding(.vertical, 16)
            .padding(.horizontal, 8)
            .frame(minHeight: 60)
            .contentShape(Rectangle())
        }
        .buttonStyle(EnvoyButtonStyle())
        .accessibilityElement(children: .combine)
    }
    // MARK: - Destinations
    @ViewBuilder
    private func developerDestination(
        _ tool: DeveloperTool
    ) -> some View {
        switch tool {
        case .audio:
            MusicView(music: music)
        case .icons:
            IconStudio()
        case .artwork:
            EnvoyOfAboveStudio()
        case .material:
            EnvoyLogoPreview()
        case .intelligence:
            if #available(iOS 26.0, *) {
                CrownPrinceView()
            } else {
                ContentUnavailableView(
                    "Intelligence unavailable",
                    systemImage: "brain",
                    description: Text(
                        "Requires iOS 26 or newer."
                    )
                )
            }
        }
    }
    // MARK: - Footer
    private var footer: some View {
        VStack(spacing: 5) {
            Text("POWERED BY ENVOY ENGINE")
                .font(
                    .system(
                        size: 9,
                        weight: .medium
                    )
                )
                .tracking(3)
            Text("VERSION \(Self.appVersion)")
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
}
// MARK: - Button Style
struct EnvoyButtonStyle: ButtonStyle {
    func makeBody(
        configuration: Configuration
    ) -> some View {
        configuration.label
            .opacity(
                configuration.isPressed ? 0.5 : 1
            )
    }
}
#Preview {
    StartView(music: GameMusic())
}
