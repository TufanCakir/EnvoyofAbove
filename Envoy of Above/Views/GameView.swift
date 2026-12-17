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
    @State private var level: GameJSON
    let fighter: Fighter
    let campaign: Campaign
    // MARK: - State
    @State private var scene: GameScene
    @State private var levelName = "Loading..."
    @State private var overlay: Overlay?
    @State private var manuallyPaused = false
    private enum Overlay: Equatable { case inventory, cards }
    private var isPaused: Bool { manuallyPaused }
    private var showInventory: Bool { overlay == .inventory }
    private var showCards: Bool { overlay == .cards }
    private var acceptsInput: Bool {
        scenePhase == .active && !manuallyPaused && overlay == nil
            && dialogue == nil && scene.combat.health > 0
    }
    @State private var errorMessage: String?
    @State private var attackTrigger = 0
    @Environment(PlayerManager.self) private var playerManager
    private var maxHealth: CGFloat { scene.combat.maxHealth }

    @State private var inventoryItems: [InventoryItem] = []
    @State private var inventoryCapacity = 16

    private enum Chapter: Equatable {
        case death, ending, door, audience, intro, outro
    }
    @State private var dialogue: Chapter?
    @State private var freeProgress = PlayerStatus()
    @AppStorage("gameHUDLayout")
    private var hudLayout = "adaptive"
    // MARK: - Theme
    private let gold = EnvoyMenuTheme.gold
    // MARK: - Initialization
    init(fighter: Fighter, campaign: Campaign, journey: PlayerStatus.Journey) {
        self.fighter = fighter
        self.campaign = campaign
        let level: GameJSON =
            fighter.isEnvoy && journey.inHell ? .ashHall : .hellArena
        _level = State(initialValue: level)
        let gameScene = GameScene(
            size: CGSize(width: 400, height: 800)
        )
        if fighter.isEnvoy,
            campaign.story.chapters.indices.contains(journey.completed)
        {
            gameScene.chapter = campaign.story.chapters[journey.completed]
            gameScene.chapterNumber = journey.completed + 1
        }
        gameScene.scaleMode = .resizeFill
        gameScene.configure(level: level, fighter: fighter, pact: campaign.pact)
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
                if let action = scene.combat.interaction,
                    acceptsInput
                {
                    Button {
                        do { try scene.interact() } catch {
                            errorMessage = error.localizedDescription
                        }
                    } label: {
                        Label(action, systemImage: "hand.tap.fill")
                            .font(.subheadline.bold())
                            .padding(.horizontal, 14)
                            .frame(minHeight: 44)
                            .background(
                                Color.envoySurface.opacity(0.94),
                                in: Rectangle()
                            )
                            .overlay {
                                Rectangle().strokeBorder(
                                    gold.opacity(0.35),
                                    lineWidth: 1
                                )
                            }
                            .foregroundStyle(gold)
                    }
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, isLandscape ? 100 : 150)
                }
                if isPaused && overlay == nil && dialogue == nil {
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
                        cards: campaign.cards,
                        remaining: playerManager.status.availableCards,
                        onConsume: consumeCard,
                        onClose: closeCards
                    )
                    .zIndex(200)
                }
                if let chapter = dialogue {
                    let story = campaign.story
                    let lines = dialogueLines(chapter)
                    StoryDialogue(
                        lines: lines,
                        visit: chapter == .door ? story.visit : []
                    ) {
                        dialogue = nil
                        if chapter == .death || chapter == .outro {
                            travel(to: .ashHall)
                        } else if scene.combat.health > 0 && !isPaused {
                            resumeGame()
                        }
                    }
                    .id(chapter)
                    .zIndex(300)
                }
            }
        }
        .background(.black)
        .preferredColorScheme(.dark)
        .statusBarHidden(true)
        .persistentSystemOverlays(.hidden)
        .onAppear {
            let manager = playerManager
            let combat = scene.combat
            if fighter.isEnvoy {
                combat.applyProgress(manager.status)
                combat.setWounds(manager.status.hellfireWounds)
                scene.onChest = { chest in
                    manager.update {
                        $0.journey.food = min(9, $0.journey.food + chest.food)
                        $0.journey.water = min(
                            9,
                            $0.journey.water + chest.water
                        )
                    }
                }
                scene.onDoor = handleDoor
                if level == .hellArena && scene.chapter != nil {
                    scene.isPaused = true
                    dialogue = .intro
                }
                scene.onDefeat = { isBoss in
                    manager.update { _ = $0.gainXP(isBoss ? 40 : 10) }
                    combat.applyProgress(manager.status)
                }
            } else {
                let progress = $freeProgress
                scene.onDefeat = { isBoss in
                    _ = progress.wrappedValue.gainXP(isBoss ? 40 : 10)
                    combat.applyProgress(progress.wrappedValue)
                }
            }
            do {
                let name = try level.decode(LevelDefinition.self).name
                levelName =
                    level == .ashHall ? name : scene.chapter?.title ?? name
            } catch {
                errorMessage = error.localizedDescription
            }
        }
        .onChange(of: overlay) { _, _ in synchronizePause() }
        .onChange(of: dialogue) { _, _ in synchronizePause() }
        .onChange(of: manuallyPaused) { _, _ in synchronizePause() }
        .onDisappear {
            scene.isPaused = true
            scene.onDefeat = nil
            scene.onDoor = nil
            scene.onChest = nil
            scene.stopMovement()
        }
        .onChange(of: scene.combat.health) { _, value in
            if value <= 0 {
                overlay = nil
                pauseGame()
                if fighter.isEnvoy {
                    playerManager.update { $0.journey.inHell = true }
                    dialogue = .death
                }
            }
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
            acceptsInput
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
                Text(
                    "\(scene.combat.floorNumber) · \(scene.combat.direction) \(scene.combat.objective)"
                )
                .font(.caption.bold())
                .foregroundStyle(gold)
                .padding(5)
                .background(Color.envoySurface.opacity(0.92), in: Rectangle())
            }
            if fighter.isEnvoy {
                let stock = playerManager.status.journey
                HStack {
                    Label(stock.food.formatted(), systemImage: "fork.knife")
                    Label(stock.water.formatted(), systemImage: "drop.fill")
                }
                .font(.caption.bold()).foregroundStyle(gold)
            }
            if scene.combat.blessing {
                Text("Yarmas Segen").font(.caption.bold()).foregroundStyle(gold)
            }
            if fighter.isEnvoy, scene.combat.wounds > 0 {
                let needsFood = playerManager.status.hunger > 0
                let stock = playerManager.status.journey
                let empty = (needsFood ? stock.food : stock.water) == 0
                Button {
                    playerManager.update { $0.tendWound() }
                    scene.combat.setWounds(playerManager.status.hellfireWounds)
                } label: {
                    HStack(spacing: 6) {
                        Image(
                            systemName: needsFood ? "fork.knife" : "drop.fill"
                        )
                        Text(
                            empty
                                ? "Truhe suchen"
                                : (needsFood ? "Essen" : "Wasser aufgießen")
                        )
                        Text(
                            level == .ashHall
                                ? "×\(scene.combat.wounds) · sicher"
                                : "×\(scene.combat.wounds) · \(scene.combat.burnSeconds)s"
                        )
                        .monospacedDigit()
                    }
                    .font(.caption.bold()).foregroundStyle(gold)
                    .padding(.horizontal, 8).frame(minHeight: 44)
                    .background(
                        Color.envoySurface.opacity(0.94),
                        in: Rectangle()
                    )
                    .overlay {
                        Rectangle().strokeBorder(
                            gold.opacity(0.35),
                            lineWidth: 1
                        )
                    }
                }
                .disabled(empty)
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
                    powerButton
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
            guard acceptsInput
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
    @ViewBuilder
    private var powerButton: some View {
        if fighter.isEnvoy {
            CardButton(
                availableCards: playerManager.status.availableCards,
                action: openCards
            )
            .disabled(
                level == .ashHall || playerManager.status.availableCards == 0
            )
        } else {
            Button {
                guard acceptsInput else { return }
                scene.summon()
            } label: {
                ZStack {
                    GameIcon(id: "magic").frame(width: 38, height: 38)
                    if scene.combat.summonCooldown > 0 {
                        Text(Int(ceil(scene.combat.summonCooldown)).formatted())
                            .font(.headline.monospacedDigit())
                            .padding(6).background(
                                .black.opacity(0.85),
                                in: Circle()
                            )
                    }
                }
                .frame(width: 60, height: 60)
                .background(.black.opacity(0.65), in: Circle())
                .overlay(Circle().stroke(gold.opacity(0.6)))
            }
            .buttonStyle(GameControlButtonStyle())
            .accessibilityLabel(fighter.power)
            .disabled(scene.combat.summonCooldown > 0)
        }
    }
    private func openCards() {
        guard acceptsInput
        else {
            return
        }
        scene.stopMovement()
        scene.isPaused = true
        overlay = .cards
    }
    private func closeCards() {
        overlay = nil
        scene.stopMovement()
        synchronizePause()
    }
    private func consumeCard(_ card: CardDefinition) {
        guard fighter.isEnvoy, showCards, dialogue == nil,
            scenePhase == .active,
            !manuallyPaused, level != .ashHall, scene.combat.health > 0,
            card.consumable,
            playerManager.status.canConsumeCard
        else { return }
        let blessed = campaign.pact.blesses(
            card,
            roll: Double.random(in: 0..<1)
        )
        playerManager.update { status in
            status.consumeCard(hellfireCost: card.cost.hellfireWounds)
            status.increaseHunger(1)
            if blessed { status.blessedCards += 1 }
        }
        scene.activate(
            card.effect,
            blessed: blessed,
            multiplier: campaign.pact.blessingMultiplier
        )
        scene.combat.setWounds(playerManager.status.hellfireWounds)
        closeCards()
        if playerManager.status.availableCards == 0 {
            scene.isPaused = true
            dialogue = .ending
        }
    }
    // MARK: - Header
    private var header: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 6) {
                Text(verbatim: fighter.name.uppercased())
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
                    .foregroundStyle(Color.envoyTextSecondary)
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
                Image(systemName: "pause.fill")
                    .foregroundStyle(gold)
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
        guard acceptsInput else { return }
        scene.stopMovement()
        scene.isPaused = true
        overlay = .inventory
    }
    private func closeInventory() {
        overlay = nil
        scene.stopMovement()
        synchronizePause()
    }
    // MARK: - Controls
    private func controls(
        isLandscape: Bool
    ) -> some View {
        HStack(alignment: .bottom) {
            joystick(size: isLandscape ? 110 : 104)
            Spacer(minLength: 16)
            powerButton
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
                            attackTrigger &+= 1
                        }
                    },
                    size: attack.id == "heavy-attack"
                        ? 48 : 56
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
                    Text(
                        scene.combat.health > 0
                            ? "PAUSED" : fighter.isEnvoy ? "HÖLLE" : "DEFEATED"
                    )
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
                        .foregroundStyle(Color.envoyTextSecondary)
                    EnvoyMenuDivider()
                    VStack(spacing: 12) {
                        if scene.combat.health > 0 {
                            pauseButton("CONTINUE", action: resumeGame)
                        }
                        if fighter.isEnvoy {
                            pauseButton("TÜR DER ELTERN") {
                                dialogue = .door
                            }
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
                        .foregroundStyle(Color.envoyTextSecondary)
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
    private func synchronizePause() {
        let blocked = !acceptsInput
        if blocked { scene.stopMovement() }
        scene.isPaused = blocked
    }
    private func pauseGame() {
        scene.stopMovement()
        scene.isPaused = true
        manuallyPaused = true
    }
    private func resumeGame() {
        guard scenePhase == .active, overlay == nil, dialogue == nil,
            scene.combat.health > 0
        else {
            return
        }
        scene.stopMovement()
        manuallyPaused = false
        synchronizePause()
    }
    private func dialogueLines(_ chapter: Chapter) -> [DialogueLine] {
        let story = campaign.story
        switch chapter {
        case .death: return story.death
        case .door: return story.door
        case .ending: return story.ending
        case .audience: return story.audience
        case .intro: return scene.chapter?.intro ?? story.prologue
        case .outro: return scene.chapter?.outro ?? story.audience
        }
    }
    private func handleDoor(_ id: String) {
        switch id {
        case "well":
            playerManager.update {
                $0.journey.food = max(3, $0.journey.food)
                $0.journey.water = max(3, $0.journey.water)
            }
            return
        case "returnGate":
            travel(to: .hellArena)
            return
        case "parents": dialogue = .door
        case "prince": dialogue = .audience
        case "finish":
            playerManager.update {
                $0.journey.completed = scene.chapterNumber
                $0.journey.inHell = true
            }
            dialogue = .outro
        default: return
        }
        scene.stopMovement()
        scene.isPaused = true
    }
    private func travel(to destination: GameJSON) {
        let progress = playerManager.status.journey.completed
        let chapters = campaign.story.chapters
        scene.chapter =
            chapters.indices.contains(progress) ? chapters[progress] : nil
        scene.chapterNumber = progress + 1
        do {
            try scene.loadLevel(destination)
            level = destination
            let hall = destination == .ashHall
            playerManager.update { $0.journey.inHell = hall }
            scene.combat.setWounds(playerManager.status.hellfireWounds)
            scene.combat.applyProgress(playerManager.status)
            levelName =
                (hall ? nil : scene.chapter?.title) ?? scene.currentLevel?.name
                ?? destination.rawValue
            manuallyPaused = false
            if !hall && scene.chapter != nil {
                dialogue = .intro
                scene.isPaused = true
            } else {
                resumeGame()
            }
        } catch { errorMessage = error.localizedDescription }
    }
    private func restartLevel() {
        do {
            scene.stopMovement()
            try scene.loadLevel(level)
            if fighter.isEnvoy {
                scene.combat.applyProgress(playerManager.status)
                scene.combat.setWounds(playerManager.status.hellfireWounds)
            } else {
                scene.combat.applyProgress(freeProgress)
            }
            levelName =
                (level == .ashHall ? nil : scene.chapter?.title) ?? scene
                .currentLevel?.name ?? level.rawValue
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
    if let campaign = try? Campaign.bundled.get(),
        let fighter = campaign.fighters.first
    {
        GameView(fighter: fighter, campaign: campaign, journey: .init())
            .environment(PlayerManager())
    }
}
#Preview("Landscape", traits: .landscapeLeft) {
    if let campaign = try? Campaign.bundled.get(),
        let fighter = campaign.fighters.first
    {
        GameView(fighter: fighter, campaign: campaign, journey: .init())
            .environment(PlayerManager())
    }
}
