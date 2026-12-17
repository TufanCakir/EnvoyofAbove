//
//  GameScene.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SpriteKit
import SwiftUI

@MainActor
final class GameScene: SKScene {

    // MARK: - Nodes

    private let world = SKNode()
    private let environment = SKNode()
    private let actors = SKNode()

    private let player = SKSpriteNode()
    private let gameCamera = SKCameraNode()

    let combat = CombatManager()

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
    }
    private var tiles: [Int: SKSpriteNode] = [:]
    private var textures: [Int: SKTexture] = [:]
    private var visibleBounds = CGRect.null

    private var initialLevel: GameJSON = .hellArena

    // MARK: - State

    private var movement = CGVector.zero
    private var lastUpdateTime: TimeInterval?

    private var playerTexture: SKTexture?

    private var isConfigured = false

    // MARK: - Configuration

    func configure(level: GameJSON) {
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
        _ definition: LevelDefinition, advancing: Bool = false
    ) throws {
        if content == nil { content = try DungeonEncounters() }
        let floorNumber = advancing ? combat.floorNumber + 1 : 1
        let seed = definition.generator?.seed.map { $0 &+ UInt64(floorNumber - 1) }
        let map = try Dungeon(definition, seed: seed, content: definition.generator == nil ? nil : content)
        combat.reset()
        combat.floorNumber = floorNumber
        if !advancing {
            combat.coins = 0
            combat.sigils = 0
        }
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
        player.alpha = 1
        player.removeFromParent()

        currentLevel = definition

        backgroundColor = color(map.palette.voidColor)
        setupPlayer(definition.player, at: map.center(map.start))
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
        let x = gameCamera.position.x, y = -gameCamera.position.y
        let left = max(0, Int(floor((x - halfWidth) / side)) - 1)
        let right = min(map.columns, Int(ceil((x + halfWidth) / side)) + 1)
        let top = max(0, Int(floor((y - halfHeight) / side)) - 1)
        let bottom = min(map.rows, Int(ceil((y + halfHeight) / side)) + 1)
        guard left < right, top < bottom else { return }
        let bounds = CGRect(x: left, y: top, width: right - left, height: bottom - top)
        guard bounds != visibleBounds else { return }
        visibleBounds = bounds

        var reuse: [SKSpriteNode] = []
        for index in Array(tiles.keys) {
            let column = index % map.columns, row = index / map.columns
            if column < left || column >= right || row < top || row >= bottom,
               let node = tiles.removeValue(forKey: index) {
                reuse.append(node)
            }
        }
        for row in top..<bottom {
            for column in left..<right {
                let index = row * map.columns + column
                guard tiles[index] == nil else { continue }
                let tile = map.cells[index]
                let exposed = tile == Dungeon.wall && row + 1 < map.rows
                    && map.cells[index + map.columns] != Dungeon.wall
                let variant = (index &* 31 ^ (index >> 3)) & 3
                let key = Int(tile) * 8 + (exposed ? 4 : 0) + variant
                if textures[key] == nil {
                    textures[key] = tileTexture(tile, palette: map.palette, exposed: exposed,
                                                height: level.wallHeight / side, variant: variant)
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
    private func tileTexture(_ tile: UInt8, palette: LevelDefinition.Palette,
                             exposed: Bool, height: CGFloat, variant: Int) -> SKTexture {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: 128, height: 128), format: format)
        let image = renderer.image { output in
            let ctx = output.cgContext
            let dark = color(palette.voidColor), edge = color(palette.edge)
            let stone = color(palette.wall), fire = color(palette.glow)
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
                    fill(CGRect(x: x + 1, y: 1, width: width - 2, height: max(0, lip - 2)),
                         stone.withAlphaComponent(exposed ? 0.95 : 0.48))
                    if exposed {
                        fill(CGRect(x: x + 1, y: lip, width: width - 2, height: 128 - lip),
                             stone.withAlphaComponent(0.54))
                        fill(CGRect(x: x + 2, y: lip, width: width - 4, height: 3), edge)
                        fill(CGRect(x: x + 3, y: lip + 4, width: 3, height: 128 - lip),
                             edge.withAlphaComponent(0.3))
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
                    ctx.addLine(to: CGPoint(x: 36 + variant * 8, y: Int(y) - 13))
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
                    ctx.stroke(CGRect(x: -32, y: -32, width: 64, height: 64), width: 2)
                }
            default:
                break
            }
        }
        return SKTexture(image: image)
    }

    // MARK: - Player

    private func setupPlayer(
        _ definition: LevelPlayer, at spawn: CGPoint
    ) {

        if playerTexture == nil {
            playerTexture = makePlayerTexture()
        }

        player.texture = playerTexture

        player.color = .orange

        player.colorBlendFactor =
            playerTexture == nil ? 1 : 0

        player.name = "player"

        player.size = CGSize(
            width: definition.width,
            height: definition.height
        )

        player.anchorPoint = CGPoint(
            x: 0.5,
            y: 0.06
        )

        player.position = spawn

        player.setScale(1)


        player.zPosition = -player.position.y

        actors.addChild(player)

        if definition.idleAnimation {
            setupIdleAnimation()
        }
    }

    // MARK: - Texture

    private func makePlayerTexture() -> SKTexture? {

        let figure = PrinceFigure(
            portrait: false,
            thinking: false,
            animated: false
        )
        .frame(width: 320, height: 500)

        let renderer = ImageRenderer(
            content: figure
        )

        renderer.scale = 2
        renderer.isOpaque = false

        guard let image = renderer.uiImage else {
            return nil
        }

        let texture = SKTexture(image: image)

        texture.filteringMode = .linear

        return texture
    }

    // MARK: - Idle Animation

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

    private func place(_ spawn: DungeonEncounters.Spawn, at index: Int, map: Dungeon) {
        let node = SKNode()
        node.position = map.center(index)
        node.zPosition = -node.position.y
        actors.addChild(node)
        markers[index] = node

        func shape(_ rect: CGRect, _ tint: UIColor, oval: Bool = false) -> SKShapeNode {
            let part = oval ? SKShapeNode(ellipseIn: rect) : SKShapeNode(rect: rect, cornerRadius: 4)
            part.fillColor = tint.withAlphaComponent(0.25)
            part.strokeColor = tint
            part.lineWidth = 3
            node.addChild(part)
            return part
        }

        switch spawn {
        case .enemy(let type), .boss(let type, _):
            let boss: Bool
            if case .boss = spawn { boss = true } else { boss = false }
            let tint = color(type.color)
            node.name = type.name
            node.setScale(boss ? 1.45 : 1)
            let path = CGMutablePath()
            path.addLines(between: [
                CGPoint(x: -31, y: 0), CGPoint(x: -20, y: 44), CGPoint(x: -32, y: 85),
                CGPoint(x: -10, y: 65), CGPoint(x: 10, y: 65), CGPoint(x: 32, y: 85),
                CGPoint(x: 20, y: 44), CGPoint(x: 31, y: 0), CGPoint(x: 0, y: 12)
            ])
            path.closeSubpath()
            let body = SKShapeNode(path: path)
            body.fillColor = color("#180F23")
            body.strokeColor = tint
            body.lineWidth = 3
            body.glowWidth = boss ? 6 : 2
            node.addChild(body)
            for x in [-14, 6] {
                _ = shape(CGRect(x: x, y: 45, width: 8, height: 4), tint, oval: true)
            }
            let bar = SKSpriteNode(color: tint, size: CGSize(width: 64, height: 5))
            bar.anchorPoint = CGPoint(x: 0, y: 0.5)
            bar.position = CGPoint(x: -32, y: 94)
            bar.name = "hp"
            node.addChild(bar)
            foes[index] = Foe(type: type, boss: boss, node: node, hp: type.health)
        case .chest(let chest):
            node.name = chest.name
            let tint = color(chest.color)
            _ = shape(CGRect(x: -34, y: 0, width: 68, height: 42), tint)
            _ = shape(CGRect(x: -35, y: 26, width: 70, height: 18), tint)
            shape(CGRect(x: -6, y: 15, width: 12, height: 15), tint).fillColor = tint
        case .portal(_, let hex), .exit(let hex):
            let tint = color(hex)
            node.name = "portal"
            let ring = shape(CGRect(x: -35, y: 0, width: 70, height: 106), tint, oval: true)
            ring.glowWidth = 7
            _ = shape(CGRect(x: -26, y: 9, width: 52, height: 88), tint, oval: true)
            if case .exit = spawn {
                node.alpha = bossAlive ? 0.35 : 1
                node.name = "exit"
            }
        }
    }

    private func clearPath(from a: CGPoint, to b: CGPoint, map: Dungeon) -> Bool {
        let dx = b.x - a.x, dy = b.y - a.y
        let steps = max(1, Int(ceil(hypot(dx, dy) / (map.tileSize / 5))))
        for i in 1...steps {
            let t = CGFloat(i) / CGFloat(steps)
            if !map.canStand(at: CGPoint(x: a.x + t * dx, y: a.y + t * dy), radius: 2) {
                return false
            }
        }
        return true
    }

    private func updateEncounters(delta: CGFloat) {
        guard let map = dungeon, let content, combat.health > 0 else { return }
        let p = player.position
        let cell = Int(-p.y / map.tileSize) * map.columns + Int(p.x / map.tileSize)
        if lastCell != cell, route.indices.contains(cell) {
            lastCell = cell
            switch route[cell] - cell {
            case 1: combat.direction = "→"
            case -1: combat.direction = "←"
            case map.columns: combat.direction = "↓"
            case -map.columns: combat.direction = "↑"
            default: combat.direction = "◆"
            }
        }
        var closest = map.tileSize * content.portals.interactionDistance
        var target: Int?
        var prompt: String?
        for (index, node) in markers {
            let dx = p.x - node.position.x, dy = p.y - node.position.y
            let distance = hypot(dx, dy)
            if var foe = foes[index] {
                guard distance < map.tileSize * 4 else { continue }
                foe.cooldown = max(0, foe.cooldown - delta)
                if clearPath(from: node.position, to: p, map: map) {
                    if distance <= foe.type.range {
                        if foe.cooldown <= 0 {
                            combat.health = max(0, combat.health - foe.type.damage)
                            foe.cooldown = foe.type.cooldown
                            player.run(.sequence([.fadeAlpha(to: 0.35, duration: 0.07),
                                                  .fadeAlpha(to: 1, duration: 0.15)]), withKey: "hit")
                            if combat.health == 0 { stopMovement(); isPaused = true }
                        }
                    } else {
                        let amount = min(distance - foe.type.range * 0.85, foe.type.speed * delta) / distance
                        let next = CGPoint(x: node.position.x + dx * amount, y: node.position.y + dy * amount)
                        if map.canStand(at: next, radius: min(16, map.tileSize / 5)) {
                            node.position = next
                            node.zPosition = -next.y
                        }
                    }
                }
                foes[index] = foe
            } else if distance < closest, clearPath(from: p, to: node.position, map: map) {
                switch encounters[index] {
                case .chest(let chest): prompt = chest.name
                case .portal: prompt = String(localized: "Use portal")
                case .exit: prompt = bossAlive ? String(localized: "Defeat the boss") : String(localized: "Next floor")
                default: continue
                }
                closest = distance
                target = index
            }
        }
        nearby = target
        if combat.interaction != prompt { combat.interaction = prompt }
    }

    func interact() throws {
        guard !isPaused, let map = dungeon, let index = nearby, let spawn = encounters[index] else { return }
        switch spawn {
        case .chest(let chest):
            combat.coins += chest.coins
            combat.sigils += chest.sigils
            encounters[index] = nil
            markers.removeValue(forKey: index)?.removeFromParent()
            let reward = SKLabelNode(text: String(localized: "+\(chest.coins) coins · +\(chest.sigils) sigils"))
            reward.position = map.center(index)
            reward.position.y += 120
            reward.fontSize = 23
            reward.zPosition = player.zPosition + 500
            actors.addChild(reward)
            reward.run(.sequence([.moveBy(x: 0, y: 60, duration: 1), .fadeOut(withDuration: 0.3), .removeFromParent()]))
        case .portal(let destination, _):
            stopMovement()
            player.position = map.center(destination)
            player.zPosition = -player.position.y
            updateCameraImmediately()
            refreshTiles()
        case .exit:
            guard !bossAlive, let level = currentLevel else { return }
            try loadLevel(level, advancing: true)
        default: return
        }
        nearby = nil
        combat.interaction = nil
    }

    private func damageFoes(_ attack: AttackDefinition) {
        guard let map = dungeon else { return }
        for (index, var foe) in foes {
            let dx = foe.node.position.x - player.position.x
            let dy = foe.node.position.y - player.position.y
            let distance = hypot(dx, dy)
            guard distance <= attack.range,
                  dx * facingDirection.dx + dy * facingDirection.dy >= distance * cos(attack.angle * .pi / 360),
                  clearPath(from: player.position, to: foe.node.position, map: map) else { continue }
            foe.hp -= attack.damage
            if foe.hp > 0 {
                foe.node.childNode(withName: "hp")?.xScale = foe.hp / foe.type.health
                foes[index] = foe
                continue
            }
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
            currentLevel != nil,
            player.parent != nil,
            let attack = combat.performAttack(id)
        else {
            return false
        }

        damageFoes(attack)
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
    }

    private func updatePlayer(
        deltaTime: CGFloat
    ) {

        guard let level = currentLevel else {
            return
        }

        guard let map = dungeon, movement != .zero else { return }
        // Short, axis-separated steps prevent tunneling and let players slide along walls.
        let distance = level.player.movementSpeed * deltaTime
        let steps = max(1, Int(ceil(distance / (map.tileSize * 0.4))))
        let step = distance / CGFloat(steps)
        var position = player.position
        for _ in 0..<steps {
            let horizontal = CGPoint(x: position.x + movement.dx * step, y: position.y)
            if map.canStand(at: horizontal, radius: level.player.radius) { position = horizontal }
            let vertical = CGPoint(x: position.x, y: position.y + movement.dy * step)
            if map.canStand(at: vertical, radius: level.player.radius) { position = vertical }
        }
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
        combat.update(deltaTime: Double(deltaTime))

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
