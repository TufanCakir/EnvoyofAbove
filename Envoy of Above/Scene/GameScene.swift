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

    // MARK: - Nodes

    private let world = SKNode()
    private let environment = SKNode()
    private let actors = SKNode()

    private let player = SKSpriteNode()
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
        let attack: BossProfile.Attack
        let hazard: BossHazard
        let marker: SKShapeNode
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

    private struct Foe {
        let type: DungeonEncounters.Enemy
        let boss: Bool
        let node: SKNode
        var hp: Double
        var cooldown: Double = 0.8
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
            try loadLevel(initialLevel)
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
        // The sealed king must not return in the Envoy's repeatable contracts.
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
                forFloor: combat.floorNumber,
                isBoss: boss
            )
            let tint = color(type.color)
            node.name = type.name
            node.setScale(boss ? 1.45 : 1)
            if boss {
                let path = CGMutablePath()
                path.addLines(between: [
                    CGPoint(x: -31, y: 0), CGPoint(x: -20, y: 44),
                    CGPoint(x: -32, y: 85),
                    CGPoint(x: -10, y: 65), CGPoint(x: 10, y: 65),
                    CGPoint(x: 32, y: 85),
                    CGPoint(x: 20, y: 44), CGPoint(x: 31, y: 0),
                    CGPoint(x: 0, y: 12),
                ])
                path.closeSubpath()
                let body = SKShapeNode(path: path)
                body.fillColor = color("#180F23")
                body.strokeColor = tint
                body.lineWidth = 3
                body.glowWidth = 6
                node.addChild(body)
                if let form = baseType.form {
                    node.addChild(demon(form: form.rawValue, tint: tint))
                }
                for x in [-14, 6] {
                    let eye = SKShapeNode(
                        ellipseIn: CGRect(x: x, y: 45, width: 8, height: 4)
                    )
                    eye.fillColor = tint.withAlphaComponent(0.25)
                    eye.strokeColor = tint
                    eye.lineWidth = 3
                    node.addChild(eye)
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
                guard !combat.frozen else { continue }
                guard distance < map.tileSize * 4 || foe.pending != nil else {
                    continue
                }
                updateFoe(&foe, distance: distance, delta: delta, map: map)
                foes[index] = foe
            } else if distance < closest,
                clearPath(from: p, to: node.position, map: map)
            {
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
        distance: CGFloat,
        delta: CGFloat,
        map: Dungeon
    ) {
        let origin = foe.node.position
        let target = player.position
        foe.cooldown = max(0, foe.cooldown - delta)
        if let pending = foe.pending {
            guard foe.cooldown == 0 else { return }
            pending.marker.removeFromParent()
            foe.pending = nil
            foe.cooldown = pending.attack.cooldown
            if pending.hazard.contains(target),
                clearPath(from: origin, to: target, map: map)
            {
                hitPlayer(foe.type.damage)
            }
            return
        }

        let visible = clearPath(from: origin, to: target, map: map)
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
        let destination = visible ? target : map.center(next)
        let step = foe.type.speed * delta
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
        guard combat.takeDamage(damage) else { return }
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
        return Windup(attack: attack, hazard: hazard, marker: marker)
    }

    func interact() throws {
        guard !isPaused, let map = dungeon, let index = nearby else { return }
        if let door = doors[index] {
            onDoor?(door)
            return
        }
        guard let spawn = encounters[index] else { return }
        switch spawn {
        case .chest(let chest):
            onChest?(chest)
            combat.coins += chest.coins
            combat.sigils += chest.sigils
            encounters[index] = nil
            markers.removeValue(forKey: index)?.removeFromParent()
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
            if chapter != nil {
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
        var closest = attack.range
        var targetID = Int.max
        for (id, foe) in foes {
            let dx = foe.node.position.x - player.position.x
            let dy = foe.node.position.y - player.position.y
            let distance = hypot(dx, dy)
            guard distance > 0,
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
            damage: (attack.damage + combat.damageBonus) * combat.damageFactor,
            range: attack.range,
            angle: attack.angle,
            map: map
        )
    }

    func activate(_ effect: CardEffect, blessed: Bool, multiplier: Double) {
        combat.activate(effect, blessed: blessed)
        if effect.type == .nova, let map = dungeon {
            strike(
                damage: effect.value * (blessed ? multiplier : 1),
                range: 3 * map.tileSize,
                angle: 360,
                map: map
            )
            let ring = SKShapeNode(circleOfRadius: 3 * map.tileSize)
            ring.strokeColor = .orange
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
            guard distance <= range,
                dx * facingDirection.dx + dy * facingDirection.dy >= distance
                    * cos(angle * .pi / 360),
                clearPath(
                    from: player.position,
                    to: foe.node.position,
                    map: map
                )
            else { continue }
            if combat.lifeSteal > 0 {
                combat.health = min(
                    combat.maxHealth,
                    combat.health + min(damage, foe.hp) * combat.lifeSteal
                )
            }
            foe.hp -= damage
            if foe.hp > 0 {
                foe.node.childNode(withName: "hp")?.xScale =
                    foe.hp / foe.type.health
                foes[index] = foe
                continue
            }
            foe.pending?.marker.removeFromParent()
            onDefeat?(foe.boss)
            foes[index] = nil
            encounters[index] = nil
            markers.removeValue(forKey: index)?.removeFromParent()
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

        guard let map = dungeon, movement != .zero else { return }
        // Short, axis-separated steps prevent tunneling and let players slide along walls.
        let distance =
            level.player.movementSpeed * combat.speedFactor * deltaTime
        let steps = max(1, Int(ceil(distance / (map.tileSize * 0.4))))
        let step = distance / CGFloat(steps)
        var position = player.position
        for _ in 0..<steps {
            let horizontal = CGPoint(
                x: position.x + movement.dx * step,
                y: position.y
            )
            if map.canStand(at: horizontal, radius: level.player.radius) {
                position = horizontal
            }
            let vertical = CGPoint(
                x: position.x,
                y: position.y + movement.dy * step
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
