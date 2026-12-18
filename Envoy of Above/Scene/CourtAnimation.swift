//
//  CourtAnimation.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 18.12.26.
//

import SpriteKit
import UIKit

@MainActor
enum CourtAnimation {
    static func insignia(_ boss: SpiritArchive.Boss, tint: UIColor) -> SKNode {
        let crown = SKNode()
        crown.name = "court"
        crown.position.y = 56
        let orbit = SKNode()
        orbit.name = "orbit"
        crown.addChild(orbit)
        let count =
            3
            + (CourtAttack.Shape.allCases.firstIndex(of: boss.moves[0].shape)
                ?? 0)
        for i in 0..<count {
            let ray = SKShapeNode(
                rectOf: CGSize(width: 4, height: 17),
                cornerRadius: 2
            )
            let angle = Double(i) * 2 * .pi / Double(count)
            ray.position = CGPoint(x: -sin(angle) * 48, y: cos(angle) * 48)
            ray.zRotation = angle
            ray.fillColor = tint
            ray.strokeColor = tint
            orbit.addChild(ray)
        }
        let mark = SKLabelNode(text: boss.mark)
        mark.fontSize = 31
        mark.fontColor = tint
        mark.verticalAlignmentMode = .center
        crown.addChild(mark)
        if !UIAccessibility.isReduceMotionEnabled {
            orbit.run(
                .repeatForever(
                    .rotate(byAngle: .pi * 2, duration: Double(count))
                )
            )
        }
        return crown
    }

    static func telegraph(_ move: CourtAttack, on node: SKNode, tint: UIColor) {
        guard let crown = node.childNode(withName: "court") else { return }
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        let time = move.delay * 0.75
        let action: SKAction
        switch move.shape {
        case .beam: action = .scaleX(to: 0.25, duration: time)
        case .frost: action = .scaleY(to: 1.65, duration: time)
        case .ring: action = .scale(to: 1.6, duration: time)
        case .cross: action = .rotate(byAngle: .pi / 2, duration: time)
        case .line: action = .moveBy(x: 0, y: -35, duration: time)
        case .blaze:
            action = .group([
                .scale(to: 1.4, duration: time),
                .rotate(byAngle: .pi, duration: time),
            ])
        case .fall: action = .moveBy(x: 0, y: 58, duration: time)
        case .coin: action = .scaleX(to: -1, duration: time)
        case .twins:
            action = .repeat(
                .sequence([
                    .moveBy(x: -18, y: 0, duration: time / 4),
                    .moveBy(x: 18, y: 0, duration: time / 4),
                ]),
                count: 2
            )
        case .wheel: action = .rotate(byAngle: -.pi * 2, duration: time)
        }
        crown.run(
            .sequence([
                action,
                .group([
                    .scale(to: 1, duration: 0.18),
                    .rotate(toAngle: 0, duration: 0.18, shortestUnitArc: true),
                    .move(to: CGPoint(x: 0, y: 56), duration: 0.18),
                ]),
            ]),
            withKey: "charge"
        )
    }
}
