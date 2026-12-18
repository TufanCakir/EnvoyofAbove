//
//  RealmBackdrop.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 18.12.26.
//

import SpriteKit
import UIKit

@MainActor
enum RealmBackdrop {
    // One static texture per visited landscape, behind the existing culled tile layer.
    static func texture(realm: String, edge: UIColor, glow: UIColor)
        -> SKTexture
    {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let image = UIGraphicsImageRenderer(
            size: CGSize(width: 768, height: 768),
            format: format
        ).image { output in
            let ctx = output.cgContext
            ctx.setFillColor(
                UIColor(red: 0.035, green: 0.04, blue: 0.06, alpha: 1).cgColor
            )
            ctx.fill(CGRect(x: 0, y: 0, width: 768, height: 768))
            let colors =
                [
                    glow.withAlphaComponent(0.34).cgColor,
                    edge.withAlphaComponent(0.02).cgColor,
                ] as CFArray
            if let sky = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: colors,
                locations: [0, 1]
            ) {
                ctx.drawLinearGradient(
                    sky,
                    start: .zero,
                    end: CGPoint(x: 0, y: 768),
                    options: []
                )
            }
            ctx.setFillColor(edge.withAlphaComponent(0.65).cgColor)
            ctx.fillEllipse(in: CGRect(x: 82, y: 112, width: 104, height: 104))
            let tiers =
                [
                    "human": 1, "dead": 2, "hell": 4, "demon": 3, "divine": 6,
                    "sky": 5,
                ][realm] ?? 2
            for layer in 0..<3 {
                ctx.setFillColor(
                    UIColor.black.withAlphaComponent(
                        0.32 + Double(layer) * 0.14
                    ).cgColor
                )
                ctx.beginPath()
                ctx.move(to: CGPoint(x: 0, y: 768))
                for i in 0...48 {
                    let rise =
                        55 * sin(Double(i + layer) * 0.42) + 22
                        * cos(Double(i * 3 + layer))
                    ctx.addLine(
                        to: CGPoint(
                            x: Double(i * 16),
                            y: Double(310 + layer * 130) + rise
                        )
                    )
                }
                ctx.addLine(to: CGPoint(x: 768, y: 768))
                ctx.fillPath()
            }
            let towers: [Double] =
                switch realm {
                case "dead": [95, 690]
                case "demon": []
                case "sky": [180, 574]
                case "divine": [384]
                default: [85, 668, 240, 510]
                }
            for x in towers {
                for tier in 0..<tiers {
                    let y = 520 - Double(tier) * 39 + 55 * sin(x)
                    let w = 70 - Double(tier) * 6
                    ctx.setFillColor(
                        UIColor.black.withAlphaComponent(0.78).cgColor
                    )
                    ctx.fill(
                        CGRect(
                            x: x - w * 0.55,
                            y: y,
                            width: w * 1.1,
                            height: 48
                        )
                    )
                    ctx.move(to: CGPoint(x: x - w, y: y - 10))
                    ctx.addQuadCurve(
                        to: CGPoint(x: x, y: y - 38),
                        control: CGPoint(x: x - w / 2, y: y + 6)
                    )
                    ctx.addQuadCurve(
                        to: CGPoint(x: x + w, y: y - 10),
                        control: CGPoint(x: x + w / 2, y: y + 6)
                    )
                    ctx.addLine(to: CGPoint(x: x + w / 2, y: y + 4))
                    ctx.addLine(to: CGPoint(x: x - w / 2, y: y + 4))
                    ctx.closePath()
                    ctx.setStrokeColor(edge.withAlphaComponent(0.55).cgColor)
                    ctx.drawPath(using: .fillStroke)
                    ctx.setFillColor(glow.withAlphaComponent(0.65).cgColor)
                    for dx in [-16, 0, 16] {
                        ctx.fill(
                            CGRect(
                                x: x + Double(dx),
                                y: y + 10,
                                width: 3,
                                height: 12
                            )
                        )
                    }
                }
            }
            ctx.setLineWidth(2)
            ctx.setStrokeColor(edge.withAlphaComponent(0.52).cgColor)
            ctx.setFillColor(glow.withAlphaComponent(0.55).cgColor)
            switch realm {
            case "human":
                for i in 0...15 {
                    let x = Double(i * 52)
                    let y = 172 + sin(x / 248) * 62
                    ctx.move(to: CGPoint(x: x, y: y))
                    ctx.addLine(
                        to: CGPoint(
                            x: x + 52,
                            y: 172 + sin((x + 52) / 248) * 62
                        )
                    )
                    ctx.strokePath()
                    ctx.fillEllipse(
                        in: CGRect(x: x - 8, y: y, width: 16, height: 24)
                    )
                    ctx.fill(CGRect(x: x - 1, y: y + 24, width: 2, height: 13))
                }
            case "dead":
                for i in 0..<18 {
                    let y = Double(538 + i * 12)
                    ctx.move(to: CGPoint(x: 0, y: y))
                    ctx.addCurve(
                        to: CGPoint(x: 768, y: y),
                        control1: CGPoint(x: 288, y: y - 64),
                        control2: CGPoint(x: 492, y: y + 64)
                    )
                    ctx.strokePath()
                }
                ctx.setLineWidth(13)
                ctx.addArc(
                    center: CGPoint(x: 384, y: 560),
                    radius: 166,
                    startAngle: .pi,
                    endAngle: 2 * .pi,
                    clockwise: false
                )
                ctx.strokePath()
            case "hell":
                for i in 0..<12 {
                    let x = Double(i * 70)
                    for j in 0..<(5 + i % 4) {
                        ctx.strokeEllipse(
                            in: CGRect(
                                x: x - 6,
                                y: Double(j * 27 - 8),
                                width: 12,
                                height: 32
                            )
                        )
                    }
                }
            case "demon":
                for i in 0..<14 {
                    let x = Double(i * 58)
                    let y = 85 + 260 * abs(sin(x * 0.53))
                    ctx.move(to: CGPoint(x: x - 60, y: 640))
                    ctx.addLine(to: CGPoint(x: x + 90, y: y))
                    ctx.addLine(to: CGPoint(x: x + 12, y: 520))
                    ctx.closePath()
                    ctx.drawPath(using: .fillStroke)
                }
            case "sky":
                for x in towers {
                    ctx.move(to: CGPoint(x: x - 104, y: 519))
                    ctx.addLine(to: CGPoint(x: x, y: 658))
                    ctx.addLine(to: CGPoint(x: x + 104, y: 519))
                    ctx.closePath()
                    ctx.drawPath(using: .fillStroke)
                    ctx.strokeEllipse(
                        in: CGRect(x: x - 84, y: 123, width: 168, height: 168)
                    )
                }
            case "divine":
                for x in [128.0, 640.0] {
                    ctx.saveGState()
                    ctx.translateBy(x: x, y: 350)
                    for _ in 0..<12 {
                        ctx.rotate(by: .pi / 6)
                        ctx.strokeEllipse(
                            in: CGRect(x: -25, y: -106, width: 50, height: 106)
                        )
                    }
                    ctx.restoreGState()
                }
            default: break
            }
        }
        return SKTexture(image: image)
    }
}
