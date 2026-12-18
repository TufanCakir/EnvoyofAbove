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
    @State private var shrineOpen = false
    @State private var manuallyPaused = false
    private enum Overlay: Equatable { case inventory, cards, spirits }
    private var isPaused: Bool { manuallyPaused }
    private var showInventory: Bool { overlay == .inventory }
    private var showCards: Bool { overlay == .cards }
    private var acceptsInput: Bool {
        scenePhase == .active && !manuallyPaused && overlay == nil
            && dialogue == nil && errorMessage == nil && scene.combat.health > 0
    }
    @State private var errorMessage: String?
    @Environment(PlayerManager.self) private var playerManager
    @Environment(GameMusic.self) private var music
    @State private var priorTrack: Int?
    private static let scores: [SpiritTrials.Ending] =
        (try? SixRealms.read("audio_profiles")) ?? []
    private var musicCue: String? {
        guard fighter.isEnvoy, let state = playerManager.status.spirit else {
            return nil
        }
        if state.fallen { return "ferry" }
        if scene.combat.manifestSeconds > 0 { return "form" }
        if overlay == .spirits && shrineOpen { return "shrine" }
        guard let stage = scene.stage else { return nil }
        if !state.active { return "end" }
        if state.targets(stage).count > 1 {
            return stage.boss == nil ? "clash" : stage.id + ".final"
        }
        if state.round > 0 && stage.boss != nil { return stage.id + ".battle" }
        if abs(state.polarity) > 65 {
            return state.polarity < 0 ? "yin" : "yang"
        }
        return stage.id
    }
    private func updateScore(_ cue: String?) async {
        while music.isLoading && !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(100))
        }
        guard !Task.isCancelled else { return }
        if let cue,
            let title = Self.scores.first(where: { $0.id == cue })?.name,
            let index = music.tracks.firstIndex(of: title)
        {
            if priorTrack == nil { priorTrack = music.selectedIndex }
            await music.selectTrack(index, temporary: true)
        } else if let index = priorTrack {
            await music.selectTrack(index, temporary: true)
            priorTrack = nil
        }
    }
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
                    .accessibilityHidden(!acceptsInput)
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
                    .padding(
                        .bottom,
                        isLandscape ? 105 : (scene.stage == nil ? 150 : 208)
                    )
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
                if overlay == .spirits {
                    SpiritPanel(
                        scene: scene,
                        arena: level == .hellArena,
                        close: closeCards,
                        enterWorld: enterWorld,
                        shrineOpen: shrineOpen
                    )
                    .zIndex(250)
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
                            overlay = .spirits
                            scene.isPaused = true
                        } else if chapter == .intro, fighter.isEnvoy,
                            playerManager.status.spirit?.completed.isEmpty
                                != false,
                            playerManager.status.spirit?.fallen != true
                        {
                            overlay = .spirits
                            scene.isPaused = true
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
            scene.soundtrack = music
            let manager = playerManager
            let combat = scene.combat
            if fighter.isEnvoy {
                scene.spiritManager = manager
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
                if manager.status.spirit?.active == true {
                    enterWorld()
                } else if manager.status.spirit?.fallen == true {
                    overlay = .spirits
                    scene.isPaused = true
                } else if level == .hellArena && scene.chapter != nil {
                    scene.isPaused = true
                    dialogue = .intro
                }
                scene.onDefeat = { isBoss in
                    manager.update {
                        _ = $0.gainXP(isBoss ? 40 : 10)
                        var path = $0.spirit ?? SpiritJourney()
                        if let db = try? SpiritTrials.bundled.get() {
                            path.add("qi", isBoss ? 30 : 5, db.laws)
                            path.points += isBoss ? 3 : 1
                            $0.spirit = path
                        }
                    }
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
                    scene.stage?.place.name
                    ?? (level == .ashHall ? name : scene.chapter?.title ?? name)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
        .task(id: musicCue) { await updateScore(musicCue) }
        .onChange(of: overlay) { _, _ in synchronizePause() }
        .onChange(of: dialogue) { _, _ in synchronizePause() }
        .onChange(of: manuallyPaused) { _, _ in synchronizePause() }
        .onChange(of: errorMessage) { _, _ in synchronizePause() }
        .onDisappear {
            scene.saveRealmPosition()
            if priorTrack != nil { Task { await updateScore(nil) } }
            scene.isPaused = true
            scene.onDefeat = nil
            scene.onDoor = nil
            scene.onChest = nil
            scene.stopMovement()
        }
        .onChange(of: scene.combat.health) { oldValue, value in
            if oldValue > 0 && value <= 0 {
                overlay = nil
                pauseGame()
                if fighter.isEnvoy {
                    playerManager.update {
                        $0.journey.inHell = true
                        if let db = try? SpiritTrials.bundled.get() {
                            var path = $0.spirit ?? SpiritJourney()
                            path.die(
                                in: scene.stage?.realm.id ?? "human",
                                db.laws
                            )
                            $0.spirit = path
                        }
                    }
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
            trigger: scene.combat.hitCount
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

    private var vitalBars: some View {
        VStack(spacing: 5) {
            HealthBarView(
                health: scene.combat.health,
                maxHealth: maxHealth
            )

            EnergyBarView(
                energy: scene.combat.energy,
                maxEnergy: scene.combat.maxEnergy
            )
        }
        .allowsHitTesting(false)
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
    @ViewBuilder private var spiritBelt: some View {
        if fighter.isEnvoy, let state = playerManager.status.spirit,
            state.active,
            let db = try? SpiritTrials.bundled.get()
        {
            SpiritBelt(scene: scene, db: db, state: state)
        }
    }

    // MARK: - Portrait HUD

    private var portraitHUD: some View {
        VStack(spacing: 6) {

            header

            portraitVitalBars

            playerStatus
                .frame(
                    maxWidth: .infinity,
                    alignment: .leading
                )

            Spacer(minLength: 0)

            VStack(spacing: 10) {
                spiritBelt

                controls(isLandscape: false)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity
        )
    }

    // MARK: - Portrait Vital Bars

    private var portraitVitalBars: some View {
        ViewThatFits(in: .horizontal) {

            HStack(spacing: 6) {

                HealthBarView(
                    health: scene.combat.health,
                    maxHealth: maxHealth
                )
                .frame(minWidth: 150, maxWidth: .infinity)

                EnergyBarView(
                    energy: scene.combat.energy,
                    maxEnergy: scene.combat.maxEnergy
                )
                .frame(minWidth: 150, maxWidth: .infinity)
            }

            vitalBars
        }
        .allowsHitTesting(false)
    }

    // MARK: - Player Status
    private var playerStatus: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                currencyHUD("coin", amount: scene.combat.coins, label: "Münzen")
                currencyHUD(
                    "sigil",
                    amount: scene.combat.sigils,
                    label: "Siegel"
                )
            }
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
        }
    }
    private func currencyHUD(_ iconID: String, amount: Int, label: String)
        -> some View
    {
        HStack(spacing: 5) {
            GameIcon(id: iconID)
                .frame(width: 20, height: 20)
                .accessibilityHidden(true)
            Text(amount.formatted())
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(gold)
                .contentTransition(.numericText())
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(amount.formatted())
    }

    // MARK: - Landscape HUD

    private var landscapeHUD: some View {
        ZStack(alignment: .leading) {

            // Hauptlayout
            VStack(spacing: 0) {

                header

                HStack(alignment: .top, spacing: 0) {
                    playerStatus
                        .frame(
                            width: 180,
                            alignment: .leading
                        )

                    Spacer(minLength: 0)
                }

                Spacer(minLength: 0)

                HStack(alignment: .bottom, spacing: 0) {

                    joystick(size: 110)

                    Spacer(minLength: 0)

                    spiritBelt

                    Spacer(minLength: 0)

                    HStack(alignment: .bottom, spacing: 12) {
                        powerButton
                        combatControls
                    }
                }
            }

            // Unabhängige Statusbalken
            vitalBars
                .frame(width: 200)
                .frame(
                    maxWidth: .infinity,
                    maxHeight: .infinity,
                    alignment: .leading
                )
                .allowsHitTesting(false)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 6)
        .frame(
            maxWidth: .infinity,
            maxHeight: .infinity
        )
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
        shrineOpen = false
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
        scene.activateCard(
            card,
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
        HStack(alignment: .top, spacing: 8) {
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
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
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
            if fighter.isEnvoy {
                Button {
                    scene.stopMovement()
                    scene.isPaused = true
                    overlay = .spirits
                } label: {
                    GameIcon(id: "sigil")
                        .frame(width: 28, height: 28)
                        .frame(width: 44, height: 44)
                        .background(Color(hex: "#681C24"), in: Circle())
                }
                .accessibilityLabel("Welten, Talismane und Codex")
                .accessibilityIdentifier("spirit.open")
                .disabled(!acceptsInput)
            }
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
                        guard acceptsInput
                        else {
                            return
                        }
                        scene.performAttack(attack.id)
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
        scene.saveRealmPosition()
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
        case .audience:
            guard let state = playerManager.status.spirit,
                let db = try? SpiritTrials.bundled.get(),
                !state.completed.isEmpty
            else { return story.audience }
            let key =
                state.trust["yarma", default: 0]
                    > state.trust["yan", default: 0] ? "ally" : "rival"
            let lines: [SpiritTrials.Ending] =
                (try? SixRealms.read("dialogues")) ?? []
            let remark =
                db.next(state) == nil
                ? db.ending(state) : lines.first { $0.id == key }?.name
            guard let remark else { return story.audience }
            return [
                DialogueLine(speaker: "Yarma", text: remark, closing: false)
            ] + story.audience
        case .intro: return scene.chapter?.intro ?? story.prologue
        case .outro: return scene.chapter?.outro ?? story.audience
        }
    }
    private func handleDoor(_ id: String) {
        switch id {
        case "shrine", "realm":
            shrineOpen = id == "shrine"
            overlay = .spirits
        case "gate":
            travel(to: .ashHall)
            overlay = .spirits
            scene.isPaused = true
            return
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
                if let db = try? SpiritTrials.bundled.get(),
                    let boss = scene.chapter?.boss
                {
                    var path = $0.spirit ?? SpiritJourney()
                    path.completeChapter(boss, db)
                    $0.spirit = path
                }
                $0.journey.completed = scene.chapterNumber
                $0.journey.inHell = true
            }
            dialogue = .outro
        default: return
        }
        scene.stopMovement()
        scene.isPaused = true
    }
    private func enterWorld() {
        do {
            let db = try SpiritTrials.bundled.get()
            var state = playerManager.status.spirit ?? SpiritJourney()
            guard !state.fallen, let destination = db.next(state) else {
                return
            }
            if !state.active
                && playerManager.status.journey.completed
                    < destination.quest.chapter
            {
                closeCards()
                if level == .ashHall { travel(to: .hellArena) }
                return
            }
            if !state.active { state.enter(db) }
            try scene.loadRealm(destination, state: state)
            playerManager.update {
                $0.spirit = state
                $0.journey.inHell = false
            }
            scene.saveRealmPosition()
            levelName = destination.place.name
            level = .hellArena
            manuallyPaused = false
            closeCards()
        } catch { errorMessage = error.localizedDescription }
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
            if hall, let path = playerManager.status.spirit, path.fallen {
                scene.combat.health = max(
                    1,
                    scene.combat.maxHealth
                        * CGFloat(path.stock["life", default: 100]) / 100
                )
            }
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
        if fighter.isEnvoy && playerManager.status.spirit?.active == true {
            enterWorld()
            return
        }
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
        scene.saveRealmPosition()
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
            .environment(GameMusic())
    }
}
#Preview("Landscape", traits: .landscapeLeft) {
    if let campaign = try? Campaign.bundled.get(),
        let fighter = campaign.fighters.first
    {
        GameView(fighter: fighter, campaign: campaign, journey: .init())
            .environment(PlayerManager())
            .environment(GameMusic())
    }
}
#Preview("Regenmarkt · Echtzeit") { realmPreview() }
#Preview("Regenmarkt · Querformat", traits: .landscapeLeft) { realmPreview() }
@MainActor @ViewBuilder private func realmPreview() -> some View {
    if let campaign = try? Campaign.bundled.get(),
        let fighter = campaign.fighters.first(where: { $0.isEnvoy }),
        let db = try? SpiritTrials.bundled.get()
    {
        let manager = PlayerManager(
            defaults: UserDefaults(suiteName: "RealmHUDPreview") ?? .standard
        )
        let _ = manager.update {
            var state = SpiritJourney()
            state.rite("offer", db)
            state.sign("city", db.laws)
            state.enter(db)
            $0.spirit = state
        }
        GameView(fighter: fighter, campaign: campaign, journey: .init())
            .environment(manager)
            .environment(GameMusic())
    }
}
