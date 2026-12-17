//
//  GameView.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SpriteKit
import SwiftUI

@MainActor
struct GameView: View {

    // MARK: - Environment

    @Environment(\.dismiss)
    private var dismiss

    @Environment(\.scenePhase)
    private var scenePhase

    // MARK: - Settings

    @AppStorage("gameHapticsEnabled")
    private var hapticsEnabled = true

    @AppStorage("gameFrameRate")
    private var frameRate = 60

    // MARK: - Configuration

    let level: GameJSON

    // MARK: - State

    @State private var scene: GameScene

    @State private var levelName = "Loading..."
    @State private var isPaused = false
    @State private var errorMessage: String?
    @State private var attackTrigger = 0
    @State private var maxHealth: CGFloat = 100
    @State private var showInventory = false
    @State private var inventoryItems: [InventoryItem] = []
    @State private var inventoryCapacity = 16
    @State private var showCards = false
    @State private var availableCards: [CardDefinition] = []
    @State private var hellfireWounds = 0
    @AppStorage("gameHUDLayout")
    private var hudLayout = "adaptive"

    // MARK: - Theme

    private let gold = EnvoyMenuTheme.gold

    // MARK: - Initialization

    init(level: GameJSON = .hellArena) {

        self.level = level

        let gameScene = GameScene(
            size: CGSize(width: 400, height: 800)
        )

        gameScene.scaleMode = .resizeFill
        gameScene.configure(level: level)

        _scene = State(initialValue: gameScene)
    }

    // MARK: - Body

    var body: some View {

        GeometryReader { geometry in

            let isLandscape =
                geometry.size.width > geometry.size.height

            ZStack {

                gameRuntime

                gameHUD(isLandscape: isLandscape)
                if let action = scene.combat.interaction, !isPaused && !showCards && !showInventory {
                    Button {
                        do { try scene.interact() }
                        catch { errorMessage = error.localizedDescription }
                    } label: {
                        Label(action, systemImage: "hand.tap.fill")
                            .font(.subheadline.bold())
                            .padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .background(.black.opacity(0.85), in: Capsule())
                            .foregroundStyle(gold)
                    }
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, isLandscape ? 100 : 150)
                }

                if isPaused && !showInventory && !showCards {

                    pauseOverlay
                        .zIndex(100)
                }

                if showInventory {

                    InventoryView(
                        items: inventoryItems,
                        capacity: inventoryCapacity,
                        coins: scene.combat.coins,
                        sigil: scene.combat.sigils,
                        onClose: closeInventory
                    )
                    .zIndex(200)
                }

                if showCards {

                    CardView(
                        cards: availableCards,
                        onConsume: consumeCard,
                        onClose: closeCards
                    )
                    .zIndex(200)
                }
            }
        }
        .background(.black)
        .preferredColorScheme(.dark)
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .onAppear {

            do {
                levelName = try level.decode(LevelDefinition.self).name
                availableCards = try GameJSON.loadCards()
            } catch {
                errorMessage = error.localizedDescription
            }
        }
        .onChange(of: scene.combat.health) { _, value in
            if value <= 0 { pauseGame() }
        }
        .onChange(of: scenePhase) { _, phase in

            if phase != .active {
                pauseGame()
            }
        }
        .sensoryFeedback(
            .impact(weight: .medium),
            trigger: attackTrigger
        ) { _, _ in
            hapticsEnabled
        }
        .alert(
            "Level Error",
            isPresented: Binding(
                get: { errorMessage != nil },
                set: { presented in
                    if !presented {
                        errorMessage = nil
                    }
                }
            )
        ) {
            Button("Close", role: .cancel) {
                exitGame()
            }
        } message: {
            Text(errorMessage ?? "")
        }
    }

    // MARK: - Runtime

    private var gameRuntime: some View {

        SpriteView(
            scene: scene,
            preferredFramesPerSecond: safeFrameRate
        )
        .ignoresSafeArea()
        .allowsHitTesting(false)
    }

    private var safeFrameRate: Int {

        switch frameRate {

        case 30, 60, 120:
            frameRate

        default:
            60
        }
    }

    // MARK: - HUD

    private func gameHUD(
        isLandscape: Bool
    ) -> some View {

        Group {

            if isLandscape && hudLayout == "adaptive" {

                landscapeHUD

            } else {

                portraitHUD
            }
        }
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity
        )
        .allowsHitTesting(
            !isPaused && !showInventory && !showCards
        )
    }

    // MARK: - Portrait HUD

    private var portraitHUD: some View {

        VStack(spacing: 12) {

            header

            playerStatus
                .frame(maxWidth: 240)
                .frame(
                    maxWidth: .infinity,
                    alignment: .leading
                )

            Spacer(minLength: 0)

            controls(isLandscape: false)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    // MARK: - Player Status

    private var playerStatus: some View {

        VStack(spacing: 4) {

            if !scene.combat.objective.isEmpty {
                Text("\(scene.combat.floorNumber) · \(scene.combat.direction) \(scene.combat.objective)")
                    .font(.caption.bold())
                    .foregroundStyle(gold)
                    .padding(5)
                    .background(.black.opacity(0.75), in: Capsule())
            }
            HealthBarView(
                health: scene.combat.health,
                maxHealth: maxHealth
            )

            EnergyBarView(
                energy: scene.combat.energy,
                maxEnergy: scene.combat.maxEnergy
            )
        }
    }

    // MARK: - Landscape HUD

    private var landscapeHUD: some View {

        ZStack {

            VStack(spacing: 6) {

                header

                playerStatus
                    .frame(maxWidth: 200)
                    .frame(
                        maxWidth: .infinity,
                        alignment: .leading
                    )

                Spacer(minLength: 0)
            }

            HStack(alignment: .bottom) {

                joystick(size: 120)

                Spacer(minLength: 16)

                HStack(
                    alignment: .bottom,
                    spacing: 12
                ) {

                    CardButton(
                        availableCards: availableCards.count,
                        action: openCards
                    )

                    combatControls
                }
            }
            .frame(
                maxHeight: .infinity,
                alignment: .bottom
            )
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 8)
    }

    // MARK: - Joystick

    private func joystick(
        size: CGFloat
    ) -> some View {

        GameJoystick(
            size: size,
            knobSize: 48,
            deadZone: 0.12,
            hapticsEnabled: hapticsEnabled
        ) { vector in

            guard !isPaused,
                !showInventory,
                !showCards
            else {

                scene.stopMovement()
                return
            }

            scene.setMovement(
                x: vector.dx,
                y: vector.dy
            )
        }
    }

    // MARK: - Card Actions

    private func openCards() {

        guard !isPaused,
            !showInventory,
            !showCards
        else {
            return
        }

        scene.stopMovement()
        scene.isPaused = true

        showCards = true
    }

    private func closeCards() {

        showCards = false

        scene.stopMovement()

        if scenePhase == .active && !isPaused && !showInventory {

            scene.isPaused = false

        } else {

            pauseGame()
        }
    }

    private func consumeCard(
        _ card: CardDefinition
    ) {

        guard card.consumable,
            let index = availableCards.firstIndex(
                where: { $0.id == card.id }
            )
        else {
            return
        }

        // Apply the supported effect.

        switch card.effect.type {

        case .heal:

            scene.combat.health = min(
                maxHealth,
                scene.combat.health + CGFloat(card.effect.value)
            )

        default:

            // Other effects require a CardManager.
            return
        }

        // Apply the price.

        hellfireWounds += card.cost.hellfireWounds

        // Remove consumed card.

        availableCards.remove(at: index)

        closeCards()
    }

    // MARK: - Header

    private var header: some View {

        HStack(alignment: .top, spacing: 16) {

            VStack(alignment: .leading, spacing: 6) {

                Text("CROWN PRINCE")
                    .font(
                        .system(
                            size: 15,
                            weight: .medium,
                            design: .serif
                        )
                    )
                    .tracking(3)
                    .foregroundStyle(gold)

                Text(levelName.uppercased())
                    .font(
                        .system(
                            size: 10,
                            weight: .medium,
                            design: .monospaced
                        )
                    )
                    .tracking(2)
                    .foregroundStyle(.secondary)

                Rectangle()
                    .fill(gold.opacity(0.35))
                    .frame(width: 100, height: 1)
            }

            Spacer()

            InventoryButton(
                itemCount: inventoryItems.count,
                action: openInventory
            )

            Button(action: pauseGame) {

                GameIcon(id: "close")
                    .frame(width: 22, height: 22)
                    .frame(width: 48, height: 48)
                    .background(
                        .black.opacity(0.65),
                        in: Circle()
                    )
                    .overlay {
                        Circle()
                            .strokeBorder(
                                gold.opacity(0.35),
                                lineWidth: 1
                            )
                    }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Pause game")
        }
    }

    // MARK: - Inventory Actions

    private func openInventory() {

        guard !isPaused else { return }

        scene.stopMovement()
        scene.isPaused = true

        showInventory = true
    }

    private func closeInventory() {

        showInventory = false

        scene.stopMovement()

        if scenePhase == .active && !isPaused {

            scene.isPaused = false

        } else {

            pauseGame()
        }
    }

    // MARK: - Controls

    private func controls(
        isLandscape: Bool
    ) -> some View {

        HStack(alignment: .bottom) {

            joystick(
                size: isLandscape ? 120 : 130
            )

            Spacer(minLength: 16)

            CardButton(
                availableCards: availableCards.count,
                action: openCards
            )

            combatControls
        }
    }

    // MARK: - Attack

    private var combatControls: some View {

        HStack(alignment: .bottom, spacing: 10) {

            ForEach(scene.combat.attacks) { attack in

                CombatButton(
                    attack: attack,
                    combat: scene.combat,
                    action: {

                        guard !isPaused,
                            !showInventory,
                            !showCards
                        else {
                            return
                        }

                        if scene.performAttack(attack.id) {
                            attackTrigger += 1
                        }
                    },
                    size: attack.id == "heavy-attack"
                        ? 60 : 76
                )
            }
        }
    }

    // MARK: - Pause Overlay

    private var pauseOverlay: some View {

        ZStack {

            Color.black
                .opacity(0.82)
                .ignoresSafeArea()

            ScrollView {

                VStack(spacing: 24) {

                    Text("ENVOY OF ABOVE")
                        .font(
                            .system(
                                size: 10,
                                design: .monospaced
                            )
                        )
                        .tracking(4)
                        .foregroundStyle(gold)

                    Text(scene.combat.health > 0 ? "PAUSED" : "DEFEATED")
                        .font(
                            .system(
                                size: 36,
                                weight: .light,
                                design: .serif
                            )
                        )
                        .tracking(8)

                    Text(levelName.uppercased())
                        .font(.caption)
                        .tracking(3)
                        .foregroundStyle(.secondary)

                    EnvoyMenuDivider()

                    VStack(spacing: 12) {

                        if scene.combat.health > 0 {
                            pauseButton("CONTINUE", action: resumeGame)
                        }

                        pauseButton(
                            "RESTART LEVEL",
                            action: restartLevel
                        )

                        pauseButton(
                            "RETURN TO MENU",
                            action: exitGame
                        )
                    }

                    EnvoyMenuDivider()

                    Text("ENVOY ENGINE")
                        .font(
                            .system(
                                size: 9,
                                design: .monospaced
                            )
                        )
                        .tracking(4)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: 320)
                .padding(32)
                .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
            .defaultScrollAnchor(.center)
        }
    }

    private func pauseButton(
        _ title: String,
        action: @escaping () -> Void
    ) -> some View {

        Button(action: action) {

            Text(title)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(EnvoyMenuButtonStyle())
    }

    // MARK: - Game Actions

    private func pauseGame() {

        scene.stopMovement()
        scene.isPaused = true

        isPaused = true
    }

    private func resumeGame() {

        guard scenePhase == .active else {
            return
        }

        scene.stopMovement()
        scene.isPaused = false

        isPaused = false
    }

    private func restartLevel() {

        do {

            scene.stopMovement()

            try scene.loadLevel(level)

            levelName =
                scene.currentLevel?.name ?? level.rawValue

            resumeGame()

        } catch {

            errorMessage = error.localizedDescription
        }
    }

    private func exitGame() {

        scene.stopMovement()
        scene.isPaused = true

        dismiss()
    }
}

// MARK: - Control Button Style

struct GameControlButtonStyle: ButtonStyle {

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    func makeBody(
        configuration: Configuration
    ) -> some View {

        configuration.label
            .scaleEffect(
                configuration.isPressed && !reduceMotion
                    ? 0.92
                    : 1
            )
            .opacity(
                configuration.isPressed ? 0.75 : 1
            )
            .animation(
                reduceMotion
                    ? nil
                    : .easeOut(duration: 0.12),
                value: configuration.isPressed
            )
    }
}

// MARK: - Previews

#Preview("Portrait") {

    GameView(level: .hellArena)
}

#Preview("Landscape", traits: .landscapeLeft) {

    GameView(level: .hellArena)
}
