//
//  BossFigure.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 18.12.26.
//

import SpriteKit
import UIKit

@MainActor
final class BossFigure: SKNode {
    let design: BossBody
    private let garment = SKNode()
    private let weapon = SKNode()
    private let mantle = SKNode()
    private let ink = UIColor(red: 0.035, green: 0.035, blue: 0.06, alpha: 1)
    private let trim: UIColor
    private let robe: UIColor

    required init?(coder: NSCoder) { nil }

    init(_ body: BossBody, trim: UIColor, robe: UIColor) {
        design = body
        self.trim = trim
        self.robe = robe
        super.init()
        name = "figure"
        addChild(garment)
        garment.addChild(mantle)
        let w = body.shoulder
        let h = body.torso
        let skirt = body.hem
        let hat = body.crown
        if body.weapon == .hound {
            polygon(
                [
                    -43, 13, -30, 42, -8, 32, 28, 40, 52, 61, 44, 24, 24, 18,
                    30, 0, 17, 0, 5, 14, -20, 11, -32, 0, -41, 0,
                ],
                robe,
                garment
            )
            polygon(
                [
                    -40, 25, -57, 32, -45, 48, -48, 68, -31, 54, -13, 63, -19,
                    36,
                ],
                ink,
                garment
            )
            polygon([-48, 44, -30, 42, -42, 39], trim, garment)
        } else {
            for sign in [-1.0, 1.0] {
                polygon(
                    [
                        sign * 5, h, sign * (w + 7), h + 7, sign * (w + 1),
                        h - 9, sign * (w + 10), h - body.sleeve,
                        sign * 15, h - body.sleeve + 6,
                    ],
                    robe,
                    mantle
                )
                polygon(
                    [
                        sign * 7, h + 3, sign * (w + 10), h + 12, sign * w,
                        h - 4, sign * 10, h - 10,
                    ],
                    ink,
                    mantle
                )
            }
            polygon(
                [
                    -w * 0.68, h, 0, h + 7, w * 0.68, h, 14, h * 0.48, skirt, 3,
                    7, 9, 0, 0, -skirt, 5, -13, h * 0.48,
                ],
                robe,
                garment
            )
            polygon(
                [-13, h, 10, h * 0.55, 3, 8, -3, 14, 2, h * 0.52, -17, h - 2],
                ink,
                garment
            )
            polygon(
                [-15, h * 0.54, 15, h * 0.54, 15, h * 0.46, -15, h * 0.46],
                trim,
                garment
            )
            polygon(
                [-12, h + 17, -9, h + 1, 0, h - 6, 9, h + 1, 12, h + 17],
                ink,
                garment
            )
            polygon(
                [
                    -hat, h + 12, -hat - 3, h + 18, -9, h + 16, -6, h + hat + 7,
                    0, h + hat, 6, h + hat + 7, 9, h + 16, hat + 3, h + 18, hat,
                    h + 12,
                ],
                robe,
                garment
            )
            // Distinct regalia remain legible even while the weapon is hidden by a warning.
            switch body.weapon {
            case .mirror:
                for i in 0..<8 {
                    let a = Double(i) * .pi / 4
                    let x = cos(a)
                    let y = sin(a)
                    polygon(
                        [
                            19 * x - 4 * y, h + 11 + 19 * y + 4 * x, 31 * x,
                            h + 11 + 31 * y, 19 * x + 4 * y,
                            h + 11 + 19 * y - 4 * x,
                        ],
                        trim,
                        mantle
                    )
                }
            case .fork:
                for sign in [-1.0, 1.0] {
                    polygon(
                        [
                            sign * w, h, sign * (w + 6), h + 33, sign * 10,
                            h + 5,
                        ],
                        trim,
                        mantle
                    )
                }
            case .bell:
                polygon(
                    [
                        -30, h + 12, 0, h + hat + 12, 30, h + 12, 23, h + 8,
                        -23, h + 8,
                    ],
                    ink,
                    garment
                )
            case .scale:
                polygon(
                    [-42, h + 19, 42, h + 19, 38, h + 14, -38, h + 14],
                    trim,
                    garment
                )
                for x in [-36.0, 36.0] {
                    polygon(
                        [x, h + 15, x + 7, h - 8, x - 7, h - 8],
                        robe,
                        mantle
                    )
                }
            case .brush:
                polygon(
                    [-14, h + 14, -22, h + 47, 5, h + 36, 11, h + 14],
                    ink,
                    garment
                )
            case .brazier:
                polygon(
                    [
                        -19, h + 12, -28, h + 32, -9, h + 21, 0, h + 42, 11,
                        h + 21, 22, h + 31, 17, h + 12,
                    ],
                    trim,
                    garment
                )
            case .maul:
                for sign in [-1.0, 1.0] {
                    polygon(
                        [
                            sign * 12, h + 2, sign * 30, h + 21, sign * 48,
                            h + 14, sign * 49, h - 7, sign * 24, h - 12,
                        ],
                        ink,
                        mantle
                    )
                }
            case .coin:
                polygon(
                    [
                        -25, h + 4, 0, h + 38, 25, h + 4, 19, h - 3, 0, h + 24,
                        -19, h - 3,
                    ],
                    trim,
                    garment
                )
            case .blades:
                for sign in [-1.0, 1.0] {
                    polygon(
                        [sign * 14, h, sign * 40, h + 38, sign * 34, h + 6],
                        ink,
                        mantle
                    )
                }
            case .wheel:
                for x in stride(from: -24.0, through: 24, by: 8) {
                    polygon(
                        [
                            x - 3, h + 14, x, h + 40 - abs(x) * 0.6, x + 3,
                            h + 14,
                        ],
                        robe,
                        garment
                    )
                }
            default: break
            }
            for x in [-7.0, 2.0] {
                polygon([x, h + 8, x + 5, h + 7, x + 2, h + 6], trim, garment)
            }
            let glyph = SKLabelNode(text: body.mark)
            glyph.fontColor = trim
            glyph.fontSize = 12
            glyph.position.y = h * 0.62
            garment.addChild(glyph)
            weapon.position = CGPoint(x: w + 3, y: h - 17)
            garment.addChild(weapon)
            drawWeapon(body.weapon)
        }
        let factor = min(1.0, 90 / (h + hat + 8))
        setScale(factor)
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        let rise = SKAction.moveBy(x: 0, y: 2 + hat / 8, duration: body.breath)
        garment.run(
            .repeatForever(.sequence([rise, rise.reversed()])),
            withKey: "breath"
        )
        let sway = SKAction.rotate(
            byAngle: body.swing * 0.09,
            duration: body.breath
        )
        mantle.run(.repeatForever(.sequence([sway, sway.reversed()])))
    }

    private func polygon(_ points: [Double], _ fill: UIColor, _ parent: SKNode)
    {
        let path = CGMutablePath()
        path.addLines(
            between: stride(from: 0, to: points.count, by: 2).map {
                CGPoint(x: points[$0], y: points[$0 + 1])
            }
        )
        path.closeSubpath()
        let shape = SKShapeNode(path: path)
        shape.fillColor = fill
        shape.strokeColor = trim
        shape.lineWidth = 1.25
        parent.addChild(shape)
    }

    private func drawWeapon(_ kind: BossBody.Weapon) {
        func blade(_ points: [Double]) { polygon(points, ink, weapon) }
        func disk(_ radius: Double, _ y: Double, _ x: Double = 0) {
            let ring = SKShapeNode(circleOfRadius: radius)
            ring.position = CGPoint(x: x, y: y)
            ring.fillColor = robe
            ring.strokeColor = trim
            ring.lineWidth = 2
            weapon.addChild(ring)
        }
        blade([-1, -25, 1, -25, 1, 32, -1, 32])
        switch kind {
        case .mirror:
            disk(16, 29)
            blade([-7, 26, 6, 40, 2, 28, -6, 20])
        case .hook:
            blade([-3, 25, -3, 44, 14, 49, 21, 35, 13, 39, 5, 37, 2, 24])
        case .fork:
            blade([
                -15, 48, -12, 28, 0, 18, 12, 28, 15, 48, 8, 31, 2, 28, 0, 55,
                -3, 28, -9, 32,
            ])
        case .bell:
            disk(4, 17)
            blade([-17, 18, -11, 29, -9, 40, 0, 46, 9, 40, 11, 29, 17, 18])
        case .scale:
            blade([-27, 33, 0, 38, 27, 33, 0, 34])
            for x in [-21.0, 21.0] {
                blade([x, 33, x - 9, 10, x, 6, x + 9, 10])
            }
        case .brush: blade([-6, 22, -9, 44, 0, 58, 4, 43, 7, 25])
        case .brazier:
            blade([
                -17, 29, -6, 22, 6, 22, 17, 29, 8, 45, 6, 32, 0, 51, -8, 31,
                -13, 42,
            ])
        case .maul: blade([-19, 25, -21, 43, -12, 47, 19, 44, 22, 26, 12, 23])
        case .coin:
            disk(17, 26)
            blade([-5, 21, -5, 31, 5, 31, 5, 21])
        case .blades:
            blade([-2, 1, -18, 42, -6, 36, 0, 14, 10, 44, 16, 49, 7, 10])
        case .wheel:
            disk(21, 21)
            for i in 0..<8 {
                disk(
                    2,
                    21 + sin(Double(i) * .pi / 4) * 16,
                    cos(Double(i) * .pi / 4) * 16
                )
            }
        case .fan: blade([0, 5, -24, 33, -12, 43, 2, 46, 20, 41, 27, 29])
        case .spear: blade([0, 62, -8, 27, 0, 34, 8, 27])
        case .pearl:
            disk(11, 42)
            blade([-19, 41, 0, 23, 19, 41, 13, 21, 0, 14, -13, 21])
        case .lamp:
            blade([-13, 38, 0, 48, 13, 38, 8, 12, -8, 12])
            disk(5, 25)
        case .axe: blade([-7, 21, -8, 40, 18, 53, 24, 24, 9, 29])
        case .bow: blade([0, -20, 23, 10, 0, 47, 8, 15])
        case .crown:
            blade([-20, 51, -10, 33, 0, 61, 10, 33, 20, 51, 13, 18, -13, 18])
        case .hound: break
        }
    }

    enum Motion { case step, attack, hit, block, awaken, dissolve }

    func animate(_ motion: Motion) {
        let duration = design.breath * 0.17
        let tilt = design.swing
        if motion == .dissolve {
            if UIAccessibility.isReduceMotionEnabled {
                parent?.run(
                    .sequence([
                        .fadeOut(withDuration: 0.15), .removeFromParent(),
                    ])
                )
                return
            }
            weapon.run(
                .group([
                    .rotate(byAngle: tilt * 3, duration: duration * 3),
                    .moveBy(
                        x: design.shoulder,
                        y: -design.torso,
                        duration: duration * 3
                    ),
                ])
            )
            parent?.run(
                .sequence([
                    .group([
                        .fadeOut(withDuration: duration * 3),
                        .moveBy(
                            x: tilt * 16,
                            y: design.hem,
                            duration: duration * 3
                        ),
                    ]), .removeFromParent(),
                ])
            )
            return
        }
        guard !UIAccessibility.isReduceMotionEnabled else { return }
        let target: SKNode
        let action: SKAction
        switch motion {
        case .step:
            target = garment
            action = .rotate(byAngle: tilt * 0.08, duration: duration)
        case .attack:
            target = design.weapon == .hound ? garment : weapon
            switch design.weapon {
            case .mirror, .pearl:
                action = .moveBy(x: -design.shoulder, y: 27, duration: duration)
            case .fork, .spear:
                action = .moveBy(x: -8, y: -32, duration: duration)
            case .bell: action = .rotate(byAngle: -1.6, duration: duration)
            case .scale: action = .moveBy(x: -26, y: 0, duration: duration)
            case .brush: action = .moveBy(x: -36, y: 21, duration: duration)
            case .brazier: action = .moveBy(x: 0, y: 32, duration: duration)
            case .maul, .axe:
                action = .rotate(byAngle: 2.35, duration: duration)
            case .coin: action = .moveBy(x: 22, y: 18, duration: duration)
            case .blades: action = .rotate(byAngle: -.pi, duration: duration)
            case .wheel: action = .rotate(byAngle: 2 * .pi, duration: duration)
            case .hound: action = .moveBy(x: -24, y: 7, duration: duration)
            default: action = .rotate(byAngle: tilt, duration: duration)
            }
        case .hit:
            target = garment
            action = .moveBy(x: -tilt * 6, y: 0, duration: 0.065)
        case .block:
            target = mantle
            action = .scaleX(to: 1.35, duration: duration)
        case .awaken:
            target = garment
            action = .scale(to: 1.22, duration: duration * 2)
        case .dissolve: return
        }
        guard target.action(forKey: "motion") == nil else { return }
        let reset: SKAction =
            motion == .block || motion == .awaken
            ? .scale(to: 1, duration: duration) : action.reversed()
        target.run(.sequence([action, reset]), withKey: "motion")
    }
}
