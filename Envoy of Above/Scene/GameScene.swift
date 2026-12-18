//
//  GameScene.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SpriteKit
import UIKit

@MainActor
final class GameScene: SKScene {

    // The existing SpriteKit scene owns movement, collision and combat for every realm.
    weak var soundtrack: GameMusic?
    weak var spiritManager: PlayerManager?
    private(set) var stage: SpiritTrials.Stage?
    private var guardianIndex: Int?
    private var sites: [Int: String] = [:]
    private var spiritClock = 0.0
    private var scenery: [String: SKTexture] = [:]

    func saveRealmPosition() {
        guard let stage, let manager = spiritManager, combat.health > 0,
            manager.status.spirit?.active == true
        else { return }
        let point = SpiritJourney.Checkpoint(
            id: stage.id,
            x: player.position.x,
            y: player.position.y,
            health: combat.health
        )
        if manager.status.spirit?.checkpoint != point {
            manager.update { $0.spirit?.checkpoint = point }
        }
    }

    override func didChangeSize(_ oldSize: CGSize) {
        super.didChangeSize(oldSize)
        let side = max(size.width, size.height)
        (gameCamera.childNode(withName: "landscape") as? SKSpriteNode)?.size =
            CGSize(width: side, height: side)
    }

    func loadRealm(_ destination: SpiritTrials.Stage, state: SpiritJourney)
        throws
    {
        let layout = destination.map
        let definition = try layout.definition(name: destination.place.name)
        let previousHealth = combat.health
        let coins = combat.coins
        let sigils = combat.sigils
        try loadLevel(definition)
        guard let map = dungeon, let content,
            let escort = content.enemies.types.first(where: {
                $0.phase == destination.spirit.second
            }) ?? content.enemies.types.first
        else {
            throw CocoaError(.fileReadCorruptFile)
        }
        stage = destination
        combat.health = min(combat.maxHealth, previousHealth)
        if let point = state.checkpoint, point.id == destination.id,
            (0...Double(map.columns) * map.tileSize).contains(point.x),
            (-Double(map.rows) * map.tileSize...0).contains(point.y),
            map.canStand(
                at: CGPoint(x: point.x, y: point.y),
                radius: definition.player.radius
            )
        {
            player.position = CGPoint(x: point.x, y: point.y)
            player.zPosition = -point.y
            combat.health = max(1, min(combat.maxHealth, point.health))
            updateCameraImmediately()
            refreshTiles()
        }
        let realm = destination.realm.id
        if scenery[realm] == nil {
            scenery[realm] = RealmBackdrop.texture(
                realm: realm,
                edge: color(map.palette.edge),
                glow: color(map.palette.glow)
            )
        }
        let backdrop = SKSpriteNode(texture: scenery[realm])
        backdrop.name = "landscape"
        let extent = max(size.width, size.height)
        backdrop.size = CGSize(width: extent, height: extent)
        backdrop.zPosition = -300_000
        gameCamera.addChild(backdrop)
        combat.coins = coins
        combat.sigils = sigils
        let spirit = destination.spirit
        let enemy = DungeonEncounters.Enemy(
            name: spirit.name,
            color: destination.boss?.tint ?? map.palette.glow,
            health: Double(spirit.hp),
            damage: Double(spirit.attack),
            speed: spirit.speed,
            range: 98,
            cooldown: 1.4,
            phase: spirit.phase,
            form: .guardian
        )
        let key = layout.index(layout.guardian)
        guardianIndex = key
        bossAlive = true
        encounters[key] = .boss(enemy, room: destination.place.name)
        encounters[layout.index(layout.gate)] = .exit
        if state.history["escort." + destination.id] == nil {
            encounters[layout.index(layout.escort)] = .enemy(escort)
        }
        if state.history["chest." + destination.id] == nil,
            let chest = content.chests.types.first
        {
            encounters[layout.index(layout.chest)] = .chest(chest)
        }
        placeSite("passage", at: layout.index(layout.passage), map: map)
        if state.history["quiet." + destination.id] == nil {
            placeSite("hazard", at: layout.index(layout.hazard), map: map)
        }
        placeSite("shrine", at: layout.index(layout.shrine), map: map)
        if state.history["path." + destination.id] == nil {
            placeSite("trail", at: layout.index(layout.trail), map: map)
        }
        if state.history["clue." + destination.id] == nil {
            placeSite("secret", at: layout.index(layout.secret), map: map)
        }
        guideRealm()
        // Static maps are small. Instantiate the two actors once so a restored
        // guardian has the correct HP before any input or camera movement.
        for (index, spawn) in encounters where markers[index] == nil {
            place(spawn, at: index, map: map)
        }
        let remaining = max(0, spirit.hp - state.wounds)
        foes[key]?.hp = Double(remaining)
        markers[key]?.childNode(withName: "hp")?.xScale =
            CGFloat(remaining) / CGFloat(spirit.hp)
    }

    private func placeSite(_ id: String, at index: Int, map: Dungeon) {
        let node = SKNode()
        node.position = map.center(index)
        node.zPosition = -node.position.y
        let arch = SKShapeNode(
            rectOf: CGSize(width: 62, height: 94),
            cornerRadius: 16
        )
        arch.position.y = 47
        arch.strokeColor = color(map.palette.edge)
        arch.fillColor = color(map.palette.wall)
        arch.glowWidth = 5
        node.addChild(arch)
        let label = SKLabelNode(
            text: [
                "shrine": "祭", "trail": "跡", "secret": "隱", "realm": "門",
                "passage": "道", "hazard": "煞",
            ][id]
        )
        label.fontSize = 36
        label.position.y = 34
        label.fontColor = arch.strokeColor
        node.addChild(label)
        actors.addChild(node)
        sites[index] = id
        markers[index] = node
    }

    private func guideRealm() {
        guard let stage, let map = dungeon else { return }
        let trail = stage.map.index(stage.map.trail)
        let target: Int
        if !bossAlive {
            target = stage.map.index(stage.map.gate)
            combat.objective = String(localized: "Tor zum nächsten Auftrag")
        } else if sites[trail] != nil {
            target = trail
            combat.objective = stage.place.path
        } else {
            target = stage.map.index(stage.map.guardian)
            combat.objective = stage.spirit.name
        }
        route = map.route(to: target)
        lastCell = nil
    }

    private func visitSite(_ id: String, index: Int) {
        guard id != "realm" else {
            onDoor?("realm")
            return
        }
        guard let stage, let manager = spiritManager,
            let db = try? SpiritTrials.bundled.get(),
            var state = manager.status.spirit, state.active
        else { return }
        switch id {
        case "passage":
            let key = "passage." + stage.id
            if state.previous == stage.map.keyPhase || divineForm != nil
                || state.contract == stage.patron.id
            {
                state.history[key] = 1
                manager.update { $0.spirit = state }
            }
            if state.history[key] == 1, let map = dungeon {
                stopMovement()
                player.position = map.center(stage.map.index(stage.map.landing))
                player.zPosition = -player.position.y
                updateCameraImmediately()
                refreshTiles()
            } else {
                state.message = String(
                    localized:
                        "Wirke die angezeigte Phase oder manifestiere dich. Der normale Weg bleibt offen."
                )
                manager.update { $0.spirit = state }
                onDoor?("realm")
            }
        case "hazard":
            if abs(state.polarity) <= db.laws.rules.balance.center
                || divineForm != nil
            {
                state.history["quiet." + stage.id] = 1
                state.add("karma", 3, db.laws)
                manager.update { $0.spirit = state }
                sites[index] = nil
                dismissActor(index)
            }
        case "shrine":
            soundtrack?.chime(523)
            onDoor?("shrine")
            return
        case "trail", "secret":
            state.explore(db, hidden: id == "secret")
            let key = (id == "secret" ? "clue." : "path.") + stage.id
            if state.history[key] != nil {
                sites[index] = nil
                dismissActor(index)
                guideRealm()
            } else {
                state.message = String(
                    localized:
                        "Erkunde zuerst den Weg. Die Spur verlangt Yin oder ein Artefakt und den passenden Rang."
                )
            }
            manager.update { $0.spirit = state }
            onDoor?("realm")
        default: break
        }
    }

    func canReachGuardian() -> Bool {
        guard let key = guardianIndex, let foe = foes[key], let map = dungeon
        else { return false }
        let dx = player.position.x - foe.node.position.x
        let dy = player.position.y - foe.node.position.y
        return hypot(dx, dy) <= map.tileSize * 3.2
            && clearPath(from: player.position, to: foe.node.position, map: map)
    }

    func resolveGuardian(_ outcome: String) {
        guard combat.health > 0, let stage, guardianIndex != nil,
            let manager = spiritManager,
            let db = try? SpiritTrials.bundled.get(),
            var state = manager.status.spirit,
            db.next(state)?.id == stage.id, canReachGuardian()
        else { return }
        let xp = state.finish(outcome, db)
        guard xp > 0 else { return }
        manager.update {
            $0.spirit = state
            _ = $0.gainXP(xp)
        }
        combat.applyProgress(manager.status)
        if let key = guardianIndex {
            foes[key]?.mind.set(outcome == "seal" ? .sealed : .pacified)
            if let node = foes[key]?.node {
                node.run(
                    outcome == "seal"
                        ? .scale(to: 0.04, duration: 0.35)
                        : .moveBy(x: 0, y: 42, duration: 0.35)
                )
            }
        }
        for index in Array(foes.keys) {
            foes[index]?.pending?.marker.removeFromParent()
            foes[index] = nil
            encounters[index] = nil
            dismissActor(index)
        }
        for index in Array(sites.keys) {
            dismissActor(index)
        }
        sites.removeAll()
        guardianIndex = nil
        bossAlive = false
        markers[stage.map.index(stage.map.gate)]?.alpha = 1
        combat.interaction = nil
        nearby = nil
        guideRealm()
    }

    // MARK: - Nodes

    private let world = SKNode()
    private let environment = SKNode()
    private let actors = SKNode()

    private let player = SKSpriteNode()
    private var divineForm: SpiritLaws.Form?
    private var castPhase: String?
    private var previousPhase: String?
    private var formTime = 0.0

    @discardableResult
    func manifest() -> Bool {
        guard divineForm == nil, combat.health > 0, let manager = spiritManager,
            let db = try? SpiritTrials.bundled.get(),
            var state = manager.status.spirit,
            let form = state.manifest(db.laws)
        else { return false }
        manager.update { $0.spirit = state }
        soundtrack?.chime(880)
        embody(form)
        return true
    }

    private func embody(_ form: SpiritLaws.Form) {
        divineForm = form
        formTime = Double(form.duration) * 3
        combat.manifestSeconds = Int(formTime)
        let tint = color(form.tint)
        player.color = tint
        player.colorBlendFactor = 0.4
        player.childNode(withName: "manifestation")?.removeFromParent()
        let halo = SKShapeNode(
            circleOfRadius: max(28, player.size.width * 0.55)
        )
        halo.name = "manifestation"
        halo.strokeColor = tint
        halo.glowWidth = 5
        halo.lineWidth = 2
        halo.run(
            .repeatForever(
                .sequence([
                    .fadeAlpha(to: 0.25, duration: 0.5),
                    .fadeIn(withDuration: 0.5),
                ])
            )
        )
        player.addChild(halo)
    }

    @discardableResult
    func cast(_ seal: SpiritRules.Seal) -> Bool {
        guard combat.health > 0, combat.sealCooldowns[seal.id, default: 0] == 0,
            let manager = spiritManager,
            let db = try? SpiritTrials.bundled.get()
        else { return false }
        var state = manager.status.spirit ?? SpiritJourney()
        let phase = state.previous
        guard state.spend(seal, in: stage, db: db) else { return false }
        manager.update { $0.spirit = state }
        soundtrack?.chime(seal.tone)
        combat.beginCooldown(seal, extra: stage?.id == "office" ? 1 : 0)
        let level = state.upgrades[seal.id, default: 0]
        castPhase = seal.id
        previousPhase = phase
        defer {
            castPhase = nil
            previousPhase = nil
        }
        let duration = Double(seal.duration)
        let power = Double(
            seal.power + level * db.archive.blessings["power", default: 4]
        )
        switch seal.id {
        case "wood":
            combat.activate(
                .init(type: .heal, value: power, duration: 0),
                blessed: false
            )
        case "earth" where stage?.id == "kiln": break
        case "earth":
            combat.activate(
                .init(type: .invulnerability, value: 1, duration: duration),
                blessed: false
            )
        case "metal":
            combat.activate(
                .init(type: .freeze, value: 1, duration: duration),
                blessed: false
            )
        case "water":
            combat.activate(
                .init(type: .drain, value: 0.25, duration: duration),
                blessed: false
            )
        default: break
        }
        activate(
            .init(type: .nova, value: power, duration: 0),
            blessed: false,
            multiplier: 1
        )
        return true
    }
    private var walker: PrinceDrawing?
    private var frames: [Int: SKTexture] = [:]
    private var walkPhase: CGFloat = 0
    private var poseID = -1
    private let gameCamera = SKCameraNode()

    let combat = CombatManager()
    var chapter: Campaign.Chapter?
    var chapterNumber = 1
    var onChest: ((DungeonEncounters.Chest) -> Void)?
    var onDoor: ((String) -> Void)?
    private var doors: [Int: String] = [:]
    var onDefeat: ((Bool) -> Void)?
    private var pursuit: [Int: Int] = [:]

    private struct Windup {
        let rest: Double
        let areas: [BossHazard]
        let marker: SKNode
    }

    private var facingDirection = CGVector(
        dx: 1,
        dy: 0
    )

    // MARK: - Level

    private(set) var currentLevel: LevelDefinition?

    private var dungeon: Dungeon?
    private var content: DungeonEncounters?
    private var encounters: [Int: DungeonEncounters.Spawn] = [:]
    private var markers: [Int: SKNode] = [:]
    private var foes: [Int: Foe] = [:]
    private var nearby: Int?
    private var bossAlive = false
    private var route: [Int] = []
    private var lastCell: Int?

    private func dismissActor(_ index: Int) {
        guard let node = markers.removeValue(forKey: index) else { return }
        if let figure = node.childNode(withName: "figure") as? BossFigure {
            figure.animate(.dissolve)
        } else {
            node.removeFromParent()
        }
    }

    private struct Foe {
        var figure: BossFigure? {
            node.childNode(withName: "figure") as? BossFigure
        }
        let type: DungeonEncounters.Enemy
        let boss: Bool
        let node: SKNode
        var hp: Double
        var cooldown: Double = 0.8
        var mind = SpiritMind()
        var attackIndex = 0
        var pending: Windup?
    }
    private var tiles: [Int: SKSpriteNode] = [:]
    private var encounterTextures: [String: SKTexture] = [:]
    private var textures: [Int: SKTexture] = [:]
    private var visibleBounds = CGRect.null

    private var fighter: Fighter?
    private var initialLevel: GameJSON = .hellArena

    // MARK: - State

    private var movement = CGVector.zero
    private var evade = CGVector.zero
    private var evadeTime = 0.0
    private var impactPause = 0.0
    private var displacement = 0.0

    func dodge() {
        guard !isPaused, let db = try? SpiritTrials.bundled.get(),
            currentLevel?.doors == nil
        else { return }
        let rules = db.archive.status
        let duration = Double(rules["dodgeFrames", default: 11]) / 60
        guard
            combat.evade(
                cost: Double(rules["dodgeCost", default: 18]),
                duration: duration,
                cooldown: Double(rules["dodgeCooldown", default: 85]) / 100
            )
        else { return }
        evade = facingDirection
        evadeTime = duration
        player.run(
            .sequence([
                .fadeAlpha(to: 0.42, duration: duration / 2),
                .fadeIn(withDuration: duration / 2),
            ]),
            withKey: "evade"
        )
    }

    private func registerHit(_ foe: Foe, amount: Double, map: Dungeon) {
        guard amount > 0, let db = try? SpiritTrials.bundled.get() else {
            return
        }
        if combat.lifeSteal > 0 {
            combat.health = min(
                combat.maxHealth,
                combat.health + min(amount, foe.hp) * combat.lifeSteal
            )
        }
        combat.confirmHit()
        let settings = db.archive.status
        if displacement > 0 {
            let distance =
                displacement * Double(settings["pushPercent", default: 42])
                / (foe.boss ? 250 : 100)
            let steps = max(1, Int(ceil(distance / 8)))
            for _ in 0..<steps {
                let position = CGPoint(
                    x: foe.node.position.x + facingDirection.dx * distance
                        / Double(steps),
                    y: foe.node.position.y + facingDirection.dy * distance
                        / Double(steps)
                )
                guard map.canStand(at: position, radius: 16) else { break }
                foe.node.position = position
                foe.node.zPosition = -position.y
            }
        }
        if !UIAccessibility.isReduceMotionEnabled && displacement > 30 {
            impactPause = Double(settings["hitstopMS", default: 32]) / 1000
        }
        foe.node.childNode(withName: "impact")?.removeFromParent()
        let number = SKLabelNode(text: "−" + Int(ceil(amount)).formatted())
        number.name = "impact"
        number.position.y = 107
        number.fontSize = 21
        number.fontColor = color(
            db.laws.rules.seals.first { $0.id == castPhase }?.tint ?? "#E8E5DC"
        )
        number.zPosition = 100
        foe.node.addChild(number)
        number.run(
            .sequence([
                .group([
                    .moveBy(x: 0, y: 19, duration: 0.48),
                    .fadeOut(withDuration: 0.55),
                ]), .removeFromParent(),
            ])
        )
    }
    private var lastUpdateTime: TimeInterval?

    private var isConfigured = false

    // MARK: - Configuration

    func configure(level: GameJSON, fighter: Fighter, pact: PactRules) {
        self.fighter = fighter
        combat.configure(fighter, pact: pact)
        initialLevel = level
    }

    // MARK: - Lifecycle

    override func didMove(to view: SKView) {

        guard !isConfigured else {
            lastUpdateTime = nil
            return
        }

        isConfigured = true

        backgroundColor = .black

        environment.zPosition = -200_000

        addChild(world)

        world.addChild(environment)
        world.addChild(actors)

        setupCamera()

        do {
            try combat.loadAttacks()
            if stage == nil { try loadLevel(initialLevel) }
        } catch {
            showLevelError(error)
        }
    }

    override func willMove(from view: SKView) {

        stopMovement()

        lastUpdateTime = nil
    }

    // MARK: - Level Loading

    func loadLevel(_ resource: GameJSON) throws {
        let definition = try resource.decode(
            LevelDefinition.self
        )

        try loadLevel(definition)
    }

    func loadLevel(
        _ definition: LevelDefinition,
        advancing: Bool = false
    ) throws {
        if content == nil { content = try DungeonEncounters() }
        let floorNumber = advancing ? combat.floorNumber + 1 : chapterNumber
        let seed = definition.generator?.seed.map {
            $0 &+ UInt64(floorNumber - 1)
        }
        // The sealed king must not return in Xuan's repeatable contracts.
        let contract =
            fighter?.isEnvoy == true && chapter == nil
                && definition.generator != nil
            ? content?.bosses.filter { $0.boss.form != .king }.randomElement()?
                .boss.name : nil
        let map = try Dungeon(
            definition,
            seed: seed,
            content: definition.generator == nil ? nil : content,
            bossName: definition.generator == nil
                ? nil : chapter?.boss ?? contract
        )
        stage = nil
        sites.removeAll()
        guardianIndex = nil
        divineForm = nil
        formTime = 0
        spiritClock = 0
        player.colorBlendFactor = 0
        evadeTime = 0
        impactPause = 0
        combat.reset()
        combat.floorNumber = floorNumber
        if !advancing {
            combat.coins = 0
            combat.sigils = 0
        }
        doors.removeAll()
        markers.removeAll()
        foes.removeAll()
        nearby = nil
        lastCell = nil
        encounters = map.encounters
        route = []
        bossAlive = false
        for (index, spawn) in encounters {
            if case .boss(let enemy, let room) = spawn {
                route = map.route(to: index)
                combat.objective = "\(room) · \(enemy.name)"
                bossAlive = true
            }
        }
        stopMovement()

        lastUpdateTime = nil

        gameCamera.childNode(withName: "landscape")?.removeFromParent()
        environment.removeAllChildren()
        tiles.removeAll()
        textures.removeAll()
        visibleBounds = .null
        dungeon = map
        actors.removeAllChildren()

        player.removeAllActions()
        player.removeAllChildren()
        player.zRotation = 0
        player.alpha = 1
        player.removeFromParent()

        currentLevel = definition

        backgroundColor = color(map.palette.voidColor)
        setupPlayer(definition.player, at: map.center(map.start))
        if let sites = definition.doors {
            combat.objective = String(
                localized: "↖ Eltern · ↗ Prinz · ↙ Brunnen · ↘ Erde"
            )
            for (id, point) in sites {
                let index = point[1] * map.columns + point[0]
                doors[index] = id
                let node = SKNode()
                node.position = map.center(index)
                node.zPosition = -node.position.y
                actors.addChild(node)
                markers[index] = node
                let gate = SKShapeNode(
                    rect: CGRect(
                        x: -38,
                        y: 0,
                        width: 76,
                        height: id == "well" ? 45 : 124
                    ),
                    cornerRadius: 19
                )
                gate.fillColor = color("#180F19")
                gate.strokeColor = color(id == "well" ? "#66DCFF" : "#FFB95B")
                gate.lineWidth = 4
                gate.glowWidth = 8
                node.addChild(gate)
                let label = SKLabelNode(text: doorName(id))
                label.fontSize = 24
                label.position.y = 136
                node.addChild(label)
                let flame = SKShapeNode(
                    ellipseOf: CGSize(width: 14, height: 32)
                )
                flame.fillColor = gate.strokeColor
                flame.strokeColor = gate.strokeColor
                flame.glowWidth = 8
                flame.position.y = id == "well" ? 22 : 64
                flame.run(
                    .repeatForever(
                        .sequence([
                            .scaleY(to: 0.6, duration: 0.35),
                            .scaleY(to: 1.2, duration: 0.5),
                        ])
                    )
                )
                node.addChild(flame)
            }
        }
        if fighter?.isEnvoy == true && definition.generator != nil,
            let entry = [
                map.start + 1, map.start - 1, map.start + map.columns,
                map.start - map.columns,
            ]
            .first(where: {
                map.cells.indices.contains($0)
                    && Dungeon.walkable(map.cells[$0]) && encounters[$0] == nil
            })
        {
            placeSite("realm", at: entry, map: map)
        }
        gameCamera.setScale(definition.camera.scale)
        updateCameraImmediately()
        refreshTiles()
    }

    // MARK: - Visible dungeon tiles

    private func refreshTiles() {
        guard let map = dungeon, let level = currentLevel else { return }
        let side = map.tileSize
        let halfWidth = size.width * gameCamera.xScale / 2
        let halfHeight = size.height * gameCamera.yScale / 2
        let x = gameCamera.position.x
        let y = -gameCamera.position.y
        let left = max(0, Int(floor((x - halfWidth) / side)) - 1)
        let right = min(map.columns, Int(ceil((x + halfWidth) / side)) + 1)
        let top = max(0, Int(floor((y - halfHeight) / side)) - 1)
        let bottom = min(map.rows, Int(ceil((y + halfHeight) / side)) + 1)
        guard left < right, top < bottom else { return }
        let bounds = CGRect(
            x: left,
            y: top,
            width: right - left,
            height: bottom - top
        )
        guard bounds != visibleBounds else { return }
        visibleBounds = bounds

        var reuse: [SKSpriteNode] = []
        for index in Array(tiles.keys) {
            let column = index % map.columns
            let row = index / map.columns
            if column < left || column >= right || row < top || row >= bottom,
                let node = tiles.removeValue(forKey: index)
            {
                reuse.append(node)
            }
        }
        for row in top..<bottom {
            for column in left..<right {
                let index = row * map.columns + column
                guard tiles[index] == nil else { continue }
                let tile = map.cells[index]
                let exposed =
                    tile == Dungeon.wall && row + 1 < map.rows
                    && map.cells[index + map.columns] != Dungeon.wall
                let variant = (index &* 31 ^ (index >> 3)) & 3
                let key = Int(tile) * 8 + (exposed ? 4 : 0) + variant
                if textures[key] == nil {
                    textures[key] = tileTexture(
                        tile,
                        palette: map.palette,
                        exposed: exposed,
                        height: level.wallHeight / side,
                        variant: variant
                    )
                }
                let node = reuse.popLast() ?? SKSpriteNode()
                node.texture = textures[key]
                node.size = CGSize(width: side + 0.5, height: side + 0.5)
                node.position = map.center(index)
                tiles[index] = node
                if node.parent == nil { environment.addChild(node) }
            }
        }
        for node in reuse { node.removeFromParent() }
        // Activate only encounters within a margin around the camera.
        for row in max(0, top - 4)..<min(map.rows, bottom + 4) {
            for column in max(0, left - 4)..<min(map.columns, right + 4) {
                let index = row * map.columns + column
                if let spawn = encounters[index], markers[index] == nil {
                    place(spawn, at: index, map: map)
                }
            }
        }
    }

    // Draw each stone variant once, independent of the number of rooms.
    private func tileTexture(
        _ tile: UInt8,
        palette: LevelDefinition.Palette,
        exposed: Bool,
        height: CGFloat,
        variant: Int
    ) -> SKTexture {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(
            size: CGSize(width: 128, height: 128),
            format: format
        )
        let image = renderer.image { output in
            let ctx = output.cgContext
            let dark = color(palette.voidColor)
            let edge = color(palette.edge)
            let stone = color(palette.wall)
            let fire = color(palette.glow)
            let rect = CGRect(x: 0, y: 0, width: 128, height: 128)
            func fill(_ box: CGRect, _ tint: UIColor) {
                ctx.setFillColor(tint.cgColor)
                ctx.fill(box)
            }
            func ring(_ inset: CGFloat, _ tint: UIColor, _ width: CGFloat) {
                ctx.setStrokeColor(tint.cgColor)
                ctx.setLineWidth(width)
                ctx.strokeEllipse(in: rect.insetBy(dx: inset, dy: inset))
            }
            fill(rect, dark)
            if tile == Dungeon.wall {
                let lip = exposed ? 128 * (1 - height) : 128
                let seam = CGFloat(42 + variant * 14)
                for (x, width) in [(CGFloat(0), seam), (seam, 128 - seam)] {
                    fill(
                        CGRect(
                            x: x + 1,
                            y: 1,
                            width: width - 2,
                            height: max(0, lip - 2)
                        ),
                        stone.withAlphaComponent(exposed ? 0.95 : 0.48)
                    )
                    if exposed {
                        fill(
                            CGRect(
                                x: x + 1,
                                y: lip,
                                width: width - 2,
                                height: 128 - lip
                            ),
                            stone.withAlphaComponent(0.54)
                        )
                        fill(
                            CGRect(
                                x: x + 2,
                                y: lip,
                                width: width - 4,
                                height: 3
                            ),
                            edge
                        )
                        fill(
                            CGRect(
                                x: x + 3,
                                y: lip + 4,
                                width: 3,
                                height: 128 - lip
                            ),
                            edge.withAlphaComponent(0.3)
                        )
                    }
                }
                return
            }
            fill(rect.insetBy(dx: 1, dy: 1), color(palette.floor))
            fill(rect, edge.withAlphaComponent(CGFloat(variant) * 0.018))
            ctx.setStrokeColor(edge.withAlphaComponent(0.12).cgColor)
            ctx.stroke(rect.insetBy(dx: 4, dy: 4))
            switch tile {
            case UInt8(ascii: "P"):
                fill(rect.insetBy(dx: 16, dy: 16), dark)
                fill(rect.insetBy(dx: 21, dy: 21), stone)
                ring(28, dark, 13)
                ring(28, edge, 3)
                ring(39, edge.withAlphaComponent(0.4), 2)
            case UInt8(ascii: "~"):
                fill(rect, fire.withAlphaComponent(0.26))
                ctx.setShadow(offset: .zero, blur: 14, color: fire.cgColor)
                ctx.setStrokeColor(fire.cgColor)
                ctx.setLineWidth(4)
                for i in 0..<3 {
                    let y = CGFloat(22 + i * 42)
                    ctx.move(to: CGPoint(x: 0, y: y))
                    ctx.addLine(
                        to: CGPoint(x: 36 + variant * 8, y: Int(y) - 13)
                    )
                    ctx.addLine(to: CGPoint(x: 84, y: y + 12))
                    ctx.addLine(to: CGPoint(x: 128, y: y))
                    ctx.strokePath()
                }
            case Dungeon.spawn, UInt8(ascii: "*"):
                let tint = tile == Dungeon.spawn ? fire : edge
                ctx.setShadow(offset: .zero, blur: 9, color: tint.cgColor)
                ring(9, tint, 2)
                ring(17, tint, 1)
                ctx.translateBy(x: 64, y: 64)
                ctx.setStrokeColor(tint.cgColor)
                for _ in 0..<2 {
                    ctx.rotate(by: .pi / 4)
                    ctx.stroke(
                        CGRect(x: -32, y: -32, width: 64, height: 64),
                        width: 2
                    )
                }
            default:
                break
            }
        }
        return SKTexture(image: image)
    }

    // MARK: - Player

    private func setupPlayer(
        _ definition: LevelPlayer,
        at spawn: CGPoint
    ) {

        if walker == nil, let base = PrinceAppearance.shared.current {
            walker = PrinceDrawing(fighter?.appearance(base) ?? base)
        }
        let shadow = SKShapeNode(
            ellipseOf: CGSize(
                width: definition.width * 0.62,
                height: definition.height * 0.09
            )
        )
        shadow.fillColor = .black
        shadow.strokeColor = .clear
        shadow.alpha = 0.42
        shadow.zPosition = -0.5
        player.addChild(shadow)
        facingDirection = CGVector(dx: 0, dy: -1)
        walkPhase = 0
        showPose(moving: false)

        player.name = "player"

        player.size = CGSize(
            width: definition.width,
            height: definition.height
        )

        player.anchorPoint = CGPoint(
            x: 0.5,
            y: 0.04
        )

        player.position = spawn

        player.yScale = 1

        player.zPosition = -player.position.y

        actors.addChild(player)

        if definition.idleAnimation {
            setupIdleAnimation()
        }
    }

    // MARK: - Idle Animation

    func summon() {
        guard combat.summonCooldown == 0, let skill = fighter?.summon else {
            return
        }
        combat.summon()
        let spirit = demon(
            form: skill.type == .defenseMultiplier ? 0 : 1,
            tint: color(
                skill.type == .defenseMultiplier ? "#46DCC6" : "#C674FF"
            )
        )
        spirit.zPosition = 2
        spirit.position.y = 12
        spirit.setScale(1.35)
        player.addChild(spirit)
        spirit.run(
            .sequence([
                .wait(forDuration: skill.duration - 0.25),
                .fadeOut(withDuration: 0.25), .removeFromParent(),
            ])
        )
    }

    // Mirrored armor plates, scythe wings, or the king's three-pronged crown.
    private func demon(form: Int, tint: UIColor) -> SKNode {
        let root = SKNode()
        let outlines: [[CGPoint]] = [
            [
                CGPoint(x: 8, y: 52), CGPoint(x: 56, y: 78),
                CGPoint(x: 48, y: 25), CGPoint(x: 19, y: 2),
            ],
            [
                CGPoint(x: 7, y: 36), CGPoint(x: 67, y: 96),
                CGPoint(x: 42, y: 42), CGPoint(x: 58, y: 49),
                CGPoint(x: 12, y: 9),
            ],
            [
                CGPoint(x: 0, y: 100), CGPoint(x: 13, y: 67),
                CGPoint(x: 47, y: 94), CGPoint(x: 25, y: 49),
                CGPoint(x: 0, y: 58),
            ],
        ]
        for sign: CGFloat in [-1, 1] {
            let path = CGMutablePath()
            path.addLines(between: outlines[form])
            path.closeSubpath()
            let wing = SKShapeNode(path: path)
            wing.fillColor = color("#191124")
            wing.strokeColor = tint
            wing.lineWidth = 2
            wing.glowWidth = 3
            wing.xScale = sign
            root.addChild(wing)
            if form == 1 {
                wing.run(
                    .repeatForever(
                        .sequence([
                            .rotate(byAngle: sign * 0.18, duration: 0.55),
                            .rotate(byAngle: -sign * 0.18, duration: 0.55),
                        ])
                    )
                )
            }
            let eye = SKShapeNode(ellipseOf: CGSize(width: 10, height: 5))
            eye.position = CGPoint(x: sign * 8, y: 45)
            eye.fillColor = tint
            eye.glowWidth = 4
            root.addChild(eye)
        }
        return root
    }

    private func setupIdleAnimation() {

        let breatheIn = SKAction.scaleY(
            to: 1.025,
            duration: 1.2
        )

        let breatheOut = SKAction.scaleY(
            to: 1,
            duration: 1.2
        )

        breatheIn.timingMode = .easeInEaseOut
        breatheOut.timingMode = .easeInEaseOut

        player.run(
            .repeatForever(
                .sequence([
                    breatheIn,
                    breatheOut,
                ])
            ),
            withKey: "idle"
        )
    }

    // MARK: - Dungeon encounters

    // JSON coordinates start at the upper left. Rasterize each design once per scene.
    private func encounterSprite(
        key: String,
        size: CGSize,
        colors: [String: String],
        layers: [DungeonEncounters.Layer]
    ) -> SKSpriteNode {
        let sprite = SKSpriteNode()
        sprite.size = size
        sprite.anchorPoint = CGPoint(x: 0.5, y: 0)
        if let texture = encounterTextures[key] {
            sprite.texture = texture
            return sprite
        }
        let format = UIGraphicsImageRendererFormat()
        format.scale = 2
        let image = UIGraphicsImageRenderer(size: size, format: format).image {
            output in
            let context = output.cgContext
            for layer in layers {
                guard let hex = colors[layer.paint] else { continue }
                context.setFillColor(
                    color(hex, opacity: layer.opacity ?? 1).cgColor
                )
                context.addLines(between: layer.points)
                context.closePath()
                context.fillPath()
            }
        }
        let texture = SKTexture(image: image)
        encounterTextures[key] = texture
        sprite.texture = texture
        return sprite
    }

    private func place(
        _ spawn: DungeonEncounters.Spawn,
        at index: Int,
        map: Dungeon
    ) {
        let node = SKNode()
        node.position = map.center(index)
        node.zPosition = -node.position.y
        actors.addChild(node)
        markers[index] = node

        switch spawn {
        case .enemy(let baseType), .boss(let baseType, _):
            let boss: Bool
            if case .boss = spawn { boss = true } else { boss = false }
            let type = baseType.scaled(
                forFloor: stage == nil ? combat.floorNumber : 1,
                isBoss: boss
            )
            let tint = color(type.color)
            node.name = type.name
            node.setScale(boss ? 1.45 : 1)
            if boss {
                if let design = try? SpiritTrials.bundled.get().bodies[
                    stage?.id ?? type.name
                ] {
                    let figure = BossFigure(
                        design,
                        trim: color(design.trim),
                        robe: color(design.robe)
                    )
                    node.addChild(figure)
                    figure.animate(.awaken)
                } else if let form = baseType.form {
                    node.addChild(demon(form: form.rawValue, tint: tint))
                }
                if let boss = stage?.boss {
                    let halo = CourtAnimation.insignia(boss, tint: tint)
                    halo.zPosition = -1
                    node.addChild(halo)
                }
            } else if let size = type.size, let colors = type.colors,
                let layers = type.layers
            {
                node.addChild(
                    encounterSprite(
                        key: "enemy." + type.name,
                        size: size,
                        colors: colors,
                        layers: layers
                    )
                )
            }
            let width = boss ? 64 : type.size?.width ?? 64
            let height = boss ? 85 : type.size?.height ?? 85
            let bar = SKSpriteNode(
                color: tint,
                size: CGSize(width: width, height: 5)
            )
            bar.anchorPoint = CGPoint(x: 0, y: 0.5)
            bar.position = CGPoint(x: -width / 2, y: height + 9)
            bar.name = "hp"
            node.addChild(bar)
            foes[index] = Foe(
                type: type,
                boss: boss,
                node: node,
                hp: type.health
            )
        case .chest(let chest):
            node.name = chest.name
            node.addChild(
                encounterSprite(
                    key: "chest." + chest.name,
                    size: chest.size,
                    colors: chest.colors,
                    layers: chest.layers
                )
            )
        case .portal, .exit:
            guard let portals = content?.portals else { return }
            let design: DungeonEncounters.Portals.Design
            var colors: [String: String]
            let key: String
            if case .portal(_, let hex) = spawn {
                design = portals.portal
                colors = design.colors
                colors["glow"] = hex
                key = "portal." + hex
                node.name = "portal"
            } else {
                design = portals.exit
                colors = design.colors
                key = "exit"
                node.alpha = bossAlive ? 0.35 : 1
                node.name = "exit"
            }
            node.addChild(
                encounterSprite(
                    key: key,
                    size: design.size,
                    colors: colors,
                    layers: design.layers
                )
            )
        }
    }

    private func clearPath(from a: CGPoint, to b: CGPoint, map: Dungeon) -> Bool
    {
        let dx = b.x - a.x
        let dy = b.y - a.y
        let steps = max(1, Int(ceil(hypot(dx, dy) / (map.tileSize / 5))))
        for i in 1...steps {
            let t = CGFloat(i) / CGFloat(steps)
            if !map.canStand(
                at: CGPoint(x: a.x + t * dx, y: a.y + t * dy),
                radius: 2
            ) {
                return false
            }
        }
        return true
    }

    private func doorName(_ id: String) -> String {
        switch id {
        case "parents": String(localized: "Elterntür")
        case "prince": String(localized: "Yarma")
        case "well": String(localized: "Proviant auffüllen")
        default: String(localized: "Zur Erde")
        }
    }

    private func updateEncounters(delta: CGFloat) {
        guard let map = dungeon, let content, combat.health > 0 else { return }
        let p = player.position
        let cell =
            Int(-p.y / map.tileSize) * map.columns + Int(p.x / map.tileSize)
        if let stage {
            let hidden = stage.map.index(stage.map.secret)
            let path = spiritManager?.status.spirit
            markers[hidden]?.alpha =
                (path?.polarity ?? 0) < 0 || path?.artifact != nil ? 1 : 0.1
            if sites[cell] == "hazard" && lastCell != cell && divineForm == nil,
                let db = try? SpiritTrials.bundled.get()
            {
                spiritManager?.update {
                    $0.spirit?.shift(stage.place.shift, db.laws)
                    $0.spirit?.add("qi", -8, db.laws)
                }
            }
        }
        if lastCell != cell {
            lastCell = cell
            pursuit = map.pursuitSteps(to: cell)
            if route.indices.contains(cell) {
                switch route[cell] - cell {
                case 1: combat.direction = "→"
                case -1: combat.direction = "←"
                case map.columns: combat.direction = "↓"
                case -map.columns: combat.direction = "↑"
                default: combat.direction = "◆"
                }
            }
        }
        var closest = map.tileSize * content.portals.interactionDistance
        var target: Int?
        var prompt: String?
        for (index, node) in markers {
            let dx = p.x - node.position.x
            let dy = p.y - node.position.y
            let distance = hypot(dx, dy)
            if var foe = foes[index] {
                if index == guardianIndex, distance <= map.tileSize * 3.2,
                    let state = spiritManager?.status.spirit,
                    let db = try? SpiritTrials.bundled.get()
                {
                    if let stage,
                        state.discoveries?.contains("spirit." + stage.id)
                            != true,
                        clearPath(from: p, to: node.position, map: map)
                    {
                        spiritManager?.update {
                            $0.spirit?.discoverGuardian(stage)
                        }
                    }
                    let choices =
                        foe.hp * 100 <= foe.type.health
                        * Double(db.laws.gate.threshold)
                        || (state.round == 0 && state.canResolve("soothe", db))
                    if choices && canReachGuardian() {
                        prompt = String(localized: "Schicksal wählen")
                        target = index
                        closest = 0
                    }
                    if state.round == 0 && state.canResolve("soothe", db) {
                        continue
                    }
                }
                if let stage,
                    hypot(
                        p.x - map.center(stage.map.index(stage.map.shrine)).x,
                        p.y - map.center(stage.map.index(stage.map.shrine)).y
                    ) < map.tileSize
                {
                    foe.pending?.marker.removeFromParent()
                    foe.pending = nil
                    foes[index] = foe
                    continue
                }
                guard foe.hp > 0, !combat.frozen else { continue }
                let sight =
                    foe.boss ? CGFloat(stage?.spirit.perception ?? 4) : 4
                guard distance < map.tileSize * sight || foe.pending != nil
                else {
                    continue
                }
                updateFoe(
                    &foe,
                    index: index,
                    distance: distance,
                    delta: delta,
                    map: map
                )
                foes[index] = foe
            } else if distance < closest,
                clearPath(from: p, to: node.position, map: map)
            {
                if let site = sites[index] {
                    switch site {
                    case "passage":
                        let phase = try? SpiritTrials.bundled.get().laws.rules
                            .phases.first { $0.id == stage?.map.keyPhase }
                        prompt = String(
                            localized: "Abkürzung · \(phase?.name ?? "")"
                        )
                    case "hazard":
                        prompt = String(localized: "Mit Balance beruhigen")
                    case "trail": prompt = stage?.place.path
                    case "secret": prompt = String(localized: "Spur lesen")
                    case "shrine": prompt = String(localized: "Schrein")
                    default: prompt = String(localized: "Reiche betreten")
                    }
                    closest = distance
                    target = index
                    continue
                }
                if let door = doors[index] {
                    prompt = doorName(door)
                    closest = distance
                    target = index
                    continue
                }
                switch encounters[index] {
                case .chest(let chest): prompt = chest.name
                case .portal: prompt = String(localized: "Use portal")
                case .exit:
                    prompt =
                        bossAlive
                        ? String(localized: "Defeat the boss")
                        : String(localized: "Next floor")
                default: continue
                }
                closest = distance
                target = index
            }
        }
        nearby = target
        if combat.interaction != prompt { combat.interaction = prompt }
    }

    private func updateFoe(
        _ foe: inout Foe,
        index: Int,
        distance: CGFloat,
        delta: CGFloat,
        map: Dungeon
    ) {
        let origin = foe.node.position
        let target = player.position
        foe.cooldown = max(0, foe.cooldown - delta)
        if let pending = foe.pending {
            guard foe.cooldown == 0 else { return }
            foe.figure?.animate(.attack)
            pending.marker.removeFromParent()
            foe.pending = nil
            foe.cooldown = pending.rest
            foe.mind.set(.recover, for: pending.rest * 0.35)
            if pending.areas.contains(where: { $0.contains(target) }),
                clearPath(from: origin, to: target, map: map)
            {
                hitPlayer(foe.type.damage)
            }
            return
        }

        let visible = clearPath(from: origin, to: target, map: map)
        let spirit = foe.boss ? stage?.spirit : nil
        let state = spiritManager?.status.spirit
        let exhausted = (state?.stock["qi"] ?? 100) < 20
        let opposed = (state?.polarity ?? 0) * (spirit?.polarity ?? 0) < 0
        let second = stage.map { state?.targets($0).count == 2 } ?? false
        let wasSummoned = foe.mind.summoned
        let nearHazard =
            sites[
                Int(-origin.y / map.tileSize) * map.columns
                    + Int(origin.x / map.tileSize)
            ] == "hazard"
        let sense = SpiritMind.Sense(
            visible: visible,
            threatened: state?.previous == spirit?.phase && spirit != nil,
            casting: divineForm != nil || combat.frozen,
            ally: foes.count > 1,
            second: second,
            hazard: nearHazard,
            opposed: opposed,
            depleted: exhausted,
            distance: distance / map.tileSize,
            life: foe.hp / foe.type.health,
            range: foe.type.range / map.tileSize
        )
        foe.mind.update(sense, spirit: spirit, elapsed: delta)
        switch foe.mind.state {
        case .idle, .alert, .stagger, .recover, .sealed, .pacified: return
        case .defend:
            foe.figure?.animate(.block)
            return
        case .summon:
            if !wasSummoned, let stage, let escort = content?.enemies.types.last
            {
                let key = stage.map.index(stage.map.escort)
                if markers[key] == nil {
                    encounters[key] = .enemy(escort)
                    place(.enemy(escort), at: key, map: map)
                    foe.figure?.animate(.awaken)
                }
            }
            return
        case .patrol, .dodge, .retreat:
            let path: CGVector
            if foe.mind.state == .patrol {
                let center = map.center(index)
                let angle = (lastUpdateTime ?? 0) * 0.8 + Double(index)
                path = CGVector(
                    dx: center.x + cos(angle) * 32 - origin.x,
                    dy: center.y + sin(angle) * 32 - origin.y
                )
            } else {
                let dx = origin.x - target.x
                let dy = origin.y - target.y
                path =
                    foe.mind.state == .dodge
                    ? CGVector(dx: -dy, dy: dx) : CGVector(dx: dx, dy: dy)
            }
            let speed = foe.mind.state == .patrol ? 26.0 : 210.0
            let factor = min(1, delta * speed / max(1, hypot(path.dx, path.dy)))
            let point = CGPoint(
                x: origin.x + factor * path.dx,
                y: origin.y + factor * path.dy
            )
            if map.canStand(at: point, radius: 16) {
                foe.node.position = point
                foe.node.zPosition = -point.y
            }
            return
        default: break
        }
        if let boss = stage?.boss, foe.boss, let stage, let state {
            let enraged = state.targets(stage).count > 1
            let counter =
                spirit?.temper == .counter && state.previous == spirit?.phase
            let move = boss.moves[
                enraged ? (foe.attackIndex % 2 + 1) : (counter ? 1 : 0)
            ]
            if visible && distance <= move.reach {
                guard foe.cooldown == 0 else { return }
                let areas = move.areas(from: origin, to: target)
                let group = SKNode()
                let tint = color(boss.tint)
                for area in areas {
                    let marker = SKShapeNode(path: area.path)
                    marker.strokeColor = tint
                    marker.fillColor = tint.withAlphaComponent(0.28)
                    marker.lineWidth = 3
                    group.addChild(marker)
                }
                group.zPosition = 2
                environment.addChild(group)
                if let figure = foe.figure {
                    soundtrack?.chime(figure.design.tone * (enraged ? 1.5 : 1))
                }
                CourtAnimation.telegraph(move, on: foe.node, tint: tint)
                foe.mind.set(.cast)
                foe.pending = Windup(
                    rest: move.rest,
                    areas: areas,
                    marker: group
                )
                foe.cooldown = move.delay
                foe.attackIndex += 1
                combat.objective = boss.title + (enraged ? " · II" : " · I")
                return
            }
        }
        let patterns =
            foe.type.profile?.attacks(healthFraction: foe.hp / foe.type.health)
            ?? []
        let attack =
            patterns.isEmpty ? nil : patterns[foe.attackIndex % patterns.count]
        let range = attack?.range ?? foe.type.range
        if visible && distance <= range {
            guard foe.cooldown == 0 else { return }
            if let attack, foe.boss {
                let pending = windup(
                    attack,
                    from: origin,
                    to: target,
                    tint: color(foe.type.color)
                )
                foe.pending = pending
                foe.attackIndex += 1
                foe.cooldown = attack.windup
            } else {
                hitPlayer(foe.type.damage)
                foe.cooldown = foe.type.cooldown
            }
            return
        }

        let cell =
            Int(-origin.y / map.tileSize) * map.columns
            + Int(origin.x / map.tileSize)
        guard let next = pursuit[cell] else { return }
        let radius = min(16, map.tileSize / 5)
        var destination = visible ? target : map.center(next)
        if foe.mind.state == .protect, let key = guardianIndex,
            let ally = foes[key]
        {
            destination = CGPoint(
                x: (ally.node.position.x + target.x) / 2,
                y: (ally.node.position.y + target.y) / 2
            )
        }
        var speed = foe.type.speed
        if let spirit {
            if exhausted { speed *= 1.24 }
            if opposed { speed *= 1.12 }
            switch spirit.temper {
            case .watch
            where state?.round == 0 && distance > map.tileSize * 2.5: return
            case .pursue: speed *= 1.16
            case .counter where state?.previous == spirit.phase: speed *= 1.3
            case .flank where visible && distance > 140:
                destination.x += (target.y - origin.y) * 0.45
                destination.y -= (target.x - origin.x) * 0.45
            default: break
            }
        }
        let step = speed * delta
        func advance(toward point: CGPoint) -> Bool {
            let dx = point.x - origin.x
            let dy = point.y - origin.y
            let length = hypot(dx, dy)
            guard length > 0 else { return false }
            let factor = min(length, step) / length
            let candidate = CGPoint(
                x: origin.x + dx * factor,
                y: origin.y + dy * factor
            )
            guard map.canStand(at: candidate, radius: radius) else {
                return false
            }
            foe.figure?.animate(.step)
            foe.node.position = candidate
            foe.node.zPosition = -candidate.y
            return true
        }
        // Approach the tile center first when a corner blocks the direct path.
        if !advance(toward: destination), !advance(toward: map.center(next)) {
            _ = advance(toward: map.center(cell))
        }
    }

    private func hitPlayer(_ damage: Double) {
        guard combat.canBeHit else { return }
        var amount = damage
        if let stage, let manager = spiritManager,
            var state = manager.status.spirit,
            let db = try? SpiritTrials.bundled.get()
        {
            amount = state.incoming(damage, stage: stage, db: db)
            manager.update { $0.spirit = state }
        }
        guard combat.takeDamage(amount) else { return }
        player.run(
            .sequence([
                .fadeAlpha(to: 0.35, duration: 0.07),
                .fadeAlpha(to: 1, duration: 0.15),
            ]),
            withKey: "hit"
        )
        if combat.health == 0 {
            stopMovement()
            isPaused = true
        }
    }

    private func windup(
        _ attack: BossProfile.Attack,
        from origin: CGPoint,
        to target: CGPoint,
        tint: UIColor
    ) -> Windup {
        let width = attack.width ?? 20
        let hazard: BossHazard
        switch attack.pattern {
        case .pulse:
            hazard = .circle(center: origin, radius: attack.range)
        case .ring:
            hazard = .ring(
                center: origin,
                outer: attack.range,
                inner: attack.range - width
            )
        case .beam:
            let dx = target.x - origin.x
            let dy = target.y - origin.y
            let length = hypot(dx, dy)
            let direction =
                length > 0
                ? CGVector(dx: dx / length, dy: dy / length)
                : CGVector(dx: 1, dy: 0)
            hazard = .lane(
                origin: origin,
                direction: direction,
                length: attack.range,
                halfWidth: width
            )
        }
        let marker = SKShapeNode(path: hazard.path)
        marker.name = "boss-telegraph"
        marker.strokeColor = tint
        marker.fillColor = tint.withAlphaComponent(0.25)
        marker.lineWidth = 2
        marker.zPosition = 1
        environment.addChild(marker)
        return Windup(rest: attack.cooldown, areas: [hazard], marker: marker)
    }

    func interact() throws {
        guard !isPaused, let map = dungeon, let index = nearby else { return }
        if index == guardianIndex {
            onDoor?("realm")
            return
        }
        if let site = sites[index] {
            visitSite(site, index: index)
            nearby = nil
            combat.interaction = nil
            return
        }
        if let door = doors[index] {
            onDoor?(door)
            return
        }
        guard let spawn = encounters[index] else { return }
        switch spawn {
        case .chest(let chest):
            if let stage, let db = try? SpiritTrials.bundled.get() {
                spiritManager?.update {
                    $0.spirit?.history["chest." + stage.id] = 1
                    $0.spirit?.add("soul", 8, db.laws)
                }
            }
            onChest?(chest)
            combat.coins += chest.coins
            combat.sigils += chest.sigils
            encounters[index] = nil
            dismissActor(index)
            let reward = SKLabelNode(
                text: String(
                    localized: "+\(chest.coins) coins · +\(chest.sigils) sigils"
                )
            )
            reward.position = map.center(index)
            reward.position.y += 120
            reward.fontSize = 23
            reward.zPosition = player.zPosition + 500
            actors.addChild(reward)
            reward.run(
                .sequence([
                    .moveBy(x: 0, y: 60, duration: 1),
                    .fadeOut(withDuration: 0.3), .removeFromParent(),
                ])
            )
        case .portal(let destination, _):
            stopMovement()
            player.position = map.center(destination)
            player.zPosition = -player.position.y
            updateCameraImmediately()
            refreshTiles()
        case .exit:
            guard !bossAlive, let level = currentLevel else { return }
            if stage != nil {
                onDoor?("gate")
            } else if chapter != nil {
                onDoor?("finish")
            } else {
                try loadLevel(level, advancing: true)
            }
        default: return
        }
        nearby = nil
        combat.interaction = nil
    }

    private func damageFoes(_ attack: AttackDefinition) {
        guard let map = dungeon else { return }
        // Aim the existing EoA attack arc at the nearest unobstructed opponent.
        displacement = attack.knockback
        defer { displacement = 0 }
        var closest = attack.range * (divineForm?.reach ?? 1)
        var targetID = Int.max
        for (id, foe) in foes {
            let dx = foe.node.position.x - player.position.x
            let dy = foe.node.position.y - player.position.y
            let distance = hypot(dx, dy)
            guard foe.hp > 0, distance > 0,
                distance < closest || (distance == closest && id < targetID),
                clearPath(
                    from: player.position,
                    to: foe.node.position,
                    map: map
                )
            else { continue }
            facingDirection = CGVector(dx: dx / distance, dy: dy / distance)
            closest = distance
            targetID = id
        }
        strike(
            damage: (attack.damage + combat.damageBonus
                + Double(divineForm?.power ?? 0)) * combat.damageFactor,
            range: attack.range * (divineForm?.reach ?? 1),
            angle: divineForm?.arc ?? attack.angle,
            map: map
        )
    }

    func activateCard(_ card: CardDefinition, blessed: Bool, multiplier: Double)
    {
        if let phase = card.phase, let db = try? SpiritTrials.bundled.get(),
            let seal = db.laws.rules.seals.first(where: { $0.id == phase }),
            let manager = spiritManager
        {
            var state = manager.status.spirit ?? SpiritJourney()
            previousPhase = state.previous
            castPhase = phase
            state.shift(seal.shift / 2, db.laws)
            state.previous = phase
            if blessed {
                state.add(
                    "divine",
                    db.laws.rules.pools["divine"]?.regen ?? 0,
                    db.laws
                )
            }
            manager.update { $0.spirit = state }
        }
        defer {
            castPhase = nil
            previousPhase = nil
        }
        activate(card.effect, blessed: blessed, multiplier: multiplier)
    }

    private func activate(
        _ effect: CardEffect,
        blessed: Bool,
        multiplier: Double
    ) {
        combat.activate(effect, blessed: blessed)
        if effect.type == .nova, let map = dungeon {
            strike(
                damage: effect.value * (blessed ? multiplier : 1),
                range: 3 * map.tileSize,
                angle: 360,
                map: map
            )
            let ring = SKShapeNode(circleOfRadius: 3 * map.tileSize)
            ring.strokeColor = color(
                (try? SpiritTrials.bundled.get().laws.rules.seals.first {
                    $0.id == castPhase
                }?.tint) ?? "#C6A15B"
            )
            ring.lineWidth = 6
            ring.glowWidth = 8
            ring.setScale(0.1)
            ring.position = player.position
            ring.zPosition = player.zPosition + 300
            actors.addChild(ring)
            ring.run(
                .sequence([
                    .scale(to: 1, duration: 0.3), .fadeOut(withDuration: 0.2),
                    .removeFromParent(),
                ])
            )
        }
    }

    private func strike(
        damage: Double,
        range: Double,
        angle: Double,
        map: Dungeon
    ) {
        for (index, var foe) in foes {
            let dx = foe.node.position.x - player.position.x
            let dy = foe.node.position.y - player.position.y
            let distance = hypot(dx, dy)
            guard foe.hp > 0, distance <= range,
                dx * facingDirection.dx + dy * facingDirection.dy >= distance
                    * cos(angle * .pi / 360),
                clearPath(
                    from: player.position,
                    to: foe.node.position,
                    map: map
                )
            else { continue }
            foe.mind.provoked = true
            let defending = foe.mind.state == .defend
            var impact = damage * (defending ? 0.48 : 1)
            if !defending && damage >= 65 && foe.pending == nil {
                foe.mind.set(.stagger, for: 0.24)
            }
            let phase = divineForm?.phase ?? castPhase
            if index == guardianIndex, let stage, let manager = spiritManager,
                let db = try? SpiritTrials.bundled.get(),
                var state = manager.status.spirit, state.active
            {
                guard foe.hp > 0 else { continue }
                let oldCount = state.targets(stage).count
                let dealt = state.strikeGuardian(
                    base: impact,
                    phase: phase,
                    after: previousPhase,
                    spell: castPhase != nil,
                    stage: stage,
                    db: db
                )
                if stage.id == "mirror" && castPhase != nil
                    && previousPhase == phase
                {
                    _ = combat.takeDamage(Double(dealt) / 2)
                } else if stage.id == "mask" && castPhase == nil {
                    _ = combat.takeDamage(4)
                }
                registerHit(foe, amount: Double(dealt), map: map)
                foe.figure?.animate(
                    state.targets(stage).count > oldCount
                        ? .awaken : (state.armor ? .block : .hit)
                )
                foe.hp = Double(stage.spirit.hp - state.wounds)
                if foe.hp == 0 {
                    foe.pending?.marker.removeFromParent()
                    foe.pending = nil
                    combat.objective = String(localized: "Schicksal wählen")
                }
                manager.update { $0.spirit = state }
                foe.node.childNode(withName: "hp")?.xScale =
                    foe.hp / foe.type.health
                foes[index] = foe
                continue
            }
            if let phase, let db = try? SpiritTrials.bundled.get() {
                impact *= db.laws.rules.multiplier(
                    phase,
                    against: foe.type.phase.map { [$0] } ?? [],
                    after: previousPhase
                )
            }
            if let state = spiritManager?.status.spirit,
                let db = try? SpiritTrials.bundled.get()
            {
                let rank = db.laws.ranks.last { $0.points <= state.points }
                impact +=
                    Double(rank?.bonus ?? 0)
                    + Double(max(0, state.polarity) / 10)
                if state.companion != nil {
                    impact += Double(db.archive.status["companion", default: 4])
                }
            }
            registerHit(foe, amount: min(impact, foe.hp), map: map)
            foe.figure?.animate(.hit)
            foe.hp -= impact
            if foe.hp > 0 {
                foe.node.childNode(withName: "hp")?.xScale =
                    foe.hp / foe.type.health
                foes[index] = foe
                continue
            }
            foe.pending?.marker.removeFromParent()
            if let stage {
                spiritManager?.update {
                    $0.spirit?.history["escort." + stage.id] = 1
                }
            }
            if stage == nil
                || spiritManager?.status.spirit?.history[
                    "spent." + (stage?.id ?? "")
                ] == nil
            {
                onDefeat?(foe.boss)
                if let stage {
                    spiritManager?.update {
                        $0.spirit?.history["spent." + stage.id] = 1
                    }
                }
            }
            foes[index] = nil
            encounters[index] = nil
            dismissActor(index)
            if foe.boss {
                bossAlive = false
                for (key, spawn) in encounters {
                    if case .exit = spawn {
                        markers[key]?.alpha = 1
                        route = map.route(to: key)
                        lastCell = nil
                        combat.objective = String(localized: "Next floor")
                    }
                }
            }
        }
    }

    // MARK: - Combat

    @discardableResult
    func performAttack(_ id: String) -> Bool {

        guard !isPaused,
            currentLevel?.doors == nil, currentLevel != nil,
            player.parent != nil,
            let attack = combat.performAttack(id)
        else {
            return false
        }

        damageFoes(attack)
        showPose(moving: false)
        player.run(
            .sequence([
                .rotate(toAngle: -0.13 * facingDirection.dx, duration: 0.06),
                .rotate(toAngle: 0, duration: 0.14),
            ]),
            withKey: "strike"
        )
        showAttackEffect(attack)

        return true
    }

    private func showAttackEffect(
        _ attack: AttackDefinition
    ) {

        let direction = atan2(
            facingDirection.dy,
            facingDirection.dx
        )

        let radius = CGFloat(attack.range)

        let halfAngle = CGFloat(
            attack.angle * .pi / 360
        )

        let path = CGMutablePath()

        path.move(to: .zero)

        path.addArc(
            center: .zero,
            radius: radius,
            startAngle: direction - halfAngle,
            endAngle: direction + halfAngle,
            clockwise: false
        )

        path.closeSubpath()

        let effect = SKShapeNode(path: path)

        let isHeavy = attack.id == "heavy-attack"

        effect.fillColor =
            isHeavy
            ? color("#B32138", opacity: 0.25)
            : color("#F4CC7E", opacity: 0.18)

        effect.strokeColor =
            isHeavy
            ? color("#B32138")
            : color("#F4CC7E")

        effect.lineWidth = isHeavy ? 4 : 2

        effect.position = player.position

        effect.zPosition = player.zPosition + 1

        actors.addChild(effect)

        effect.run(
            .sequence([
                .group([
                    .fadeOut(withDuration: 0.25),
                    .scale(to: 1.08, duration: 0.25),
                ]),
                .removeFromParent(),
            ])
        )
    }

    // MARK: - Movement

    private func showPose(moving: Bool) {
        let angle = atan2(abs(facingDirection.dx), -facingDirection.dy)
        let view = Int((angle * 4 / .pi).rounded())
        let frame = moving ? Int(walkPhase) : -1
        let key = view * 9 + frame + 1
        player.xScale = facingDirection.dx < 0 ? -1 : 1
        guard key != poseID else { return }
        if frames[key] == nil,
            let image = walker?.walkingImage(angle: view, frame: frame)
        {
            frames[key] = SKTexture(image: image)
        }
        player.texture = frames[key]
        poseID = key
    }

    func setMovement(x: CGFloat, y: CGFloat) {

        guard x.isFinite, y.isFinite else {
            stopMovement()
            return
        }

        let length = hypot(x, y)

        guard length.isFinite, length > 0 else {
            stopMovement()
            return
        }

        facingDirection = CGVector(
            dx: x / length,
            dy: y / length
        )

        let divisor = max(1, length)

        movement = CGVector(
            dx: x / divisor,
            dy: y / divisor
        )
    }

    func stopMovement() {
        movement = .zero
        walkPhase = 0
        if walker != nil { showPose(moving: false) }
    }

    private func updatePlayer(
        deltaTime: CGFloat
    ) {

        guard let level = currentLevel else {
            return
        }

        let direction = evadeTime > 0 ? evade : movement
        guard let map = dungeon, direction != .zero else { return }
        let boost =
            evadeTime > 0
            ? Double(
                (try? SpiritTrials.bundled.get().archive.status["dodgeSpeed"])
                    ?? 3
            ) : 1
        evadeTime = max(0, evadeTime - deltaTime)
        // Short, axis-separated steps prevent tunneling and let players slide along walls.
        let distance =
            level.player.movementSpeed * combat.speedFactor * deltaTime
            * (divineForm?.speed ?? 1) * boost
        let steps = max(1, Int(ceil(distance / (map.tileSize * 0.4))))
        let step = distance / CGFloat(steps)
        var position = player.position
        for _ in 0..<steps {
            let horizontal = CGPoint(
                x: position.x + direction.dx * step,
                y: position.y
            )
            if map.canStand(at: horizontal, radius: level.player.radius) {
                position = horizontal
            }
            let vertical = CGPoint(
                x: position.x,
                y: position.y + direction.dy * step
            )
            if map.canStand(at: vertical, radius: level.player.radius) {
                position = vertical
            }
        }
        let dx = position.x - player.position.x
        let dy = position.y - player.position.y
        let travelled = hypot(dx, dy)
        if travelled > 0.001 {
            facingDirection = CGVector(dx: dx / travelled, dy: dy / travelled)
            walkPhase =
                (walkPhase + 8 * travelled / (level.player.height * 0.94))
                .truncatingRemainder(dividingBy: 8)
        }
        showPose(moving: travelled > 0.001)
        player.position = position
        player.zPosition = -position.y
    }

    // MARK: - Camera

    private func setupCamera() {

        addChild(gameCamera)

        camera = gameCamera
    }

    private var cameraTarget: CGPoint {

        guard let level = currentLevel else {
            return player.position
        }

        return CGPoint(
            x: player.position.x + level.camera.offsetX,
            y: player.position.y + level.camera.offsetY
        )
    }

    private func updateCameraImmediately() {

        gameCamera.position = cameraTarget
    }

    private func updateCamera(
        deltaTime: CGFloat
    ) {

        guard let level = currentLevel else {
            return
        }

        let target = cameraTarget

        // Frame-rate independent smoothing.
        let smoothing =
            1
            - exp(
                -level.camera.followSpeed * deltaTime
            )

        gameCamera.position.x +=
            (target.x - gameCamera.position.x)
            * smoothing

        gameCamera.position.y +=
            (target.y - gameCamera.position.y)
            * smoothing
    }

    // MARK: - Game Loop

    override func update(_ currentTime: TimeInterval) {

        guard currentTime.isFinite else {
            lastUpdateTime = nil
            return
        }

        guard let previousTime = lastUpdateTime else {
            lastUpdateTime = currentTime
            return
        }

        lastUpdateTime = currentTime

        let deltaTime = CGFloat(
            max(
                0,
                min(currentTime - previousTime, 0.05)
            )
        )

        if impactPause > 0 {
            impactPause -= deltaTime
            return
        }
        if divineForm != nil {
            formTime -= deltaTime
            let seconds = max(0, Int(ceil(formTime)))
            if seconds != combat.manifestSeconds {
                combat.manifestSeconds = seconds
            }
            if formTime <= 0 {
                divineForm = nil
                player.colorBlendFactor = 0
                player.childNode(withName: "manifestation")?.removeFromParent()
            }
        }

        if let manager = spiritManager, currentLevel?.doors == nil {
            spiritClock += deltaTime
            if spiritClock >= 3 {
                spiritClock -= 3
                if var state = manager.status.spirit,
                    let db = try? SpiritTrials.bundled.get(),
                    let pool = db.laws.rules.pools["qi"], !state.fallen
                {
                    let balanced =
                        abs(state.polarity) <= db.laws.rules.balance.center
                    state.add(
                        "qi",
                        max(1, pool.regen / (balanced ? 2 : 4)),
                        db.laws
                    )
                    if state != manager.status.spirit {
                        manager.update { $0.spirit = state }
                    }
                }
            }
        }

        // Combat: Energy & Cooldowns
        if currentLevel?.doors == nil {
            combat.update(deltaTime: Double(deltaTime))
        }

        guard combat.health > 0 else {
            stopMovement()
            isPaused = true
            return
        }

        // Player Movement
        updatePlayer(deltaTime: deltaTime)

        // Camera Movement
        updateCamera(deltaTime: deltaTime)
        refreshTiles()
        updateEncounters(delta: deltaTime)
    }

    // MARK: - Error

    private func showLevelError(
        _ error: Error
    ) {

        let label = SKLabelNode(
            fontNamed: "Menlo"
        )

        label.text = "LEVEL LOADING FAILED"

        label.fontSize = 14
        label.fontColor = .red
        label.zPosition = 100

        gameCamera.addChild(label)

        print(
            "[Envoy Engine]",
            error.localizedDescription
        )
    }

    // MARK: - Color

    private func color(
        _ hex: String,
        opacity: CGFloat = 1
    ) -> SKColor {

        let cleaned =
            hex
            .trimmingCharacters(
                in: .whitespacesAndNewlines
            )
            .replacingOccurrences(
                of: "#",
                with: ""
            )

        guard cleaned.count == 6,
            let value = UInt64(
                cleaned,
                radix: 16
            )
        else {

            return .magenta
        }

        let alpha =
            opacity.isFinite
            ? min(1, max(0, opacity))
            : 1

        return SKColor(
            red: CGFloat((value >> 16) & 255) / 255,
            green: CGFloat((value >> 8) & 255) / 255,
            blue: CGFloat(value & 255) / 255,
            alpha: alpha
        )
    }
}
