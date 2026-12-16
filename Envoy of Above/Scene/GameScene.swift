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

    private var initialLevelID = "hell_arena"

    // MARK: - State

    private var movement = CGVector.zero
    private var lastUpdateTime: TimeInterval?

    private var playerTexture: SKTexture?

    private var isConfigured = false

    // MARK: - Configuration

    func configure(levelID: String) {
        initialLevelID = levelID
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
            try loadLevel(initialLevelID)
        } catch {
            showLevelError(error)
        }
    }

    override func willMove(from view: SKView) {

        stopMovement()

        lastUpdateTime = nil
    }

    // MARK: - Level Loading

    func loadLevel(_ id: String) throws {

        let definition = try LevelLoader.load(id)

        try loadLevel(definition)
    }

    func loadLevel(
        _ definition: LevelDefinition
    ) throws {

        try LevelLoader.validate(definition)

        stopMovement()

        lastUpdateTime = nil

        environment.removeAllChildren()
        actors.removeAllChildren()

        player.removeAllActions()
        player.removeFromParent()

        currentLevel = definition

        backgroundColor = color(
            definition.backgroundColor
        )

        setupGround(definition)
        setupGrid(definition)
        setupObjects(definition)
        setupPlayer(definition.player)

        gameCamera.setScale(
            definition.camera.scale
        )

        updateCameraImmediately()

        print(
            "[Envoy Engine] Loaded level:",
            definition.id
        )
    }

    // MARK: - Ground

    private func setupGround(
        _ level: LevelDefinition
    ) {

        let ground = SKShapeNode(
            rectOf: level.worldSize
        )

        ground.name = "ground"

        ground.fillColor = color(
            level.groundColor
        )

        ground.strokeColor = .clear
        ground.zPosition = -1000

        environment.addChild(ground)
    }

    // MARK: - Grid

    private func setupGrid(
        _ level: LevelDefinition
    ) {

        guard level.grid.enabled else {
            return
        }

        let halfWidth = level.width / 2
        let halfHeight = level.height / 2

        // Prevent excessive geometry.
        let step = max(
            level.grid.size,
            max(level.width, level.height) / 512
        )

        let path = CGMutablePath()

        for x in stride(
            from: -halfWidth,
            through: halfWidth,
            by: step
        ) {

            path.move(
                to: CGPoint(x: x, y: -halfHeight)
            )

            path.addLine(
                to: CGPoint(x: x, y: halfHeight)
            )
        }

        for y in stride(
            from: -halfHeight,
            through: halfHeight,
            by: step
        ) {

            path.move(
                to: CGPoint(x: -halfWidth, y: y)
            )

            path.addLine(
                to: CGPoint(x: halfWidth, y: y)
            )
        }

        let grid = SKShapeNode(path: path)

        grid.name = "grid"

        grid.strokeColor = color(
            level.grid.color,
            opacity: level.grid.opacity
        )

        grid.lineWidth = 1
        grid.zPosition = -999

        environment.addChild(grid)
    }

    // MARK: - Objects

    private func setupObjects(
        _ level: LevelDefinition
    ) {

        for object in level.objects {

            let node = makeObject(object)

            if object.depthSorted {
                actors.addChild(node)
            } else {
                environment.addChild(node)
            }
        }
    }

    private func makeObject(
        _ object: LevelObject
    ) -> SKNode {

        let shape: SKShapeNode

        switch object.type {

        case .rectangle:

            shape = SKShapeNode(
                rectOf: object.size
            )

        case .circle:

            shape = SKShapeNode(
                circleOfRadius:
                    min(object.width, object.height) / 2
            )

        case .ellipse:

            shape = SKShapeNode(
                ellipseOf: object.size
            )
        }

        shape.fillColor = color(
            object.fillColor,
            opacity: object.fillOpacity
        )

        shape.strokeColor = color(
            object.strokeColor,
            opacity: object.strokeOpacity
        )

        shape.lineWidth = object.lineWidth

        let container = SKNode()

        container.name = object.id
        container.position = object.position

        if object.depthSorted {

            // Position represents the object's feet.
            shape.position.y = shape.frame.height / 2

            container.zPosition =
                -object.y + object.zPosition

        } else {

            container.zPosition = object.zPosition
        }

        container.addChild(shape)

        return container
    }

    // MARK: - Player

    private func setupPlayer(
        _ definition: LevelPlayer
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

        player.position = definition.spawnPosition

        player.setScale(1)

        clampPlayerPosition()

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

        let speed = level.player.movementSpeed

        player.position.x +=
            movement.dx * speed * deltaTime

        player.position.y +=
            movement.dy * speed * deltaTime

        clampPlayerPosition()

        // Dynamic 2.5D depth sorting.
        player.zPosition = -player.position.y
    }

    // MARK: - Boundaries

    private func clampPlayerPosition() {

        guard let level = currentLevel else {
            return
        }

        let padding = level.player.boundaryPadding

        let limitX = max(
            0,
            level.width / 2 - padding
        )

        let limitY = max(
            0,
            level.height / 2 - padding
        )

        player.position.x = min(
            limitX,
            max(-limitX, player.position.x)
        )

        player.position.y = min(
            limitY,
            max(-limitY, player.position.y)
        )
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
