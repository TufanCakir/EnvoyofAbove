//
//  TempleGate.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 18.12.26.
//

import SwiftUI

struct TempleGate: View {
    let color: Color
    let realm: String

    var body: some View {
        Canvas { context, size in
            let w = size.width
            let h = size.height
            let x = w * 0.74
            let ink = Color(hex: "#08090C")
            let gold = Color(hex: "#C6A15B")
            let sky = Path(CGRect(origin: .zero, size: size))
            context.fill(
                sky,
                with: .linearGradient(
                    Gradient(colors: [ink, color, ink]),
                    startPoint: .zero,
                    endPoint: CGPoint(x: 0, y: h)
                )
            )
            let moon = CGRect(
                x: x - h * 0.29,
                y: h * 0.09,
                width: h * 0.58,
                height: h * 0.58
            )
            context.fill(Path(ellipseIn: moon), with: .color(gold.opacity(0.7)))
            for layer in 0..<3 {
                var ridge = Path()
                ridge.move(to: CGPoint(x: 0, y: h))
                for i in 0...32 {
                    let rise = sin(Double(i + 8 * layer) * 0.77) * 0.11
                    let y = h * (0.54 + Double(layer) * 0.13 + rise)
                    ridge.addLine(to: CGPoint(x: w * Double(i) / 32, y: y))
                }
                ridge.addLine(to: CGPoint(x: w, y: h))
                context.fill(
                    ridge,
                    with: .color(ink.opacity(0.38 + Double(layer) * 0.18))
                )
            }
            let tiers =
                [
                    "sky": 4, "dead": 2, "hell": 3, "demon": 2, "human": 1,
                    "divine": 5,
                ][realm] ?? 2
            for i in 0..<tiers {
                let y = h * (0.7 - CGFloat(i) * 0.106)
                let span = h * (0.47 - CGFloat(i) * 0.053)
                for side in [-1.0, 1.0] {
                    let pillar = CGRect(
                        x: x + side * span * 0.54,
                        y: y,
                        width: 4,
                        height: h - y
                    )
                    context.fill(Path(pillar), with: .color(ink))
                }
                var roof = Path()
                roof.move(to: CGPoint(x: x - span, y: y - 10))
                roof.addQuadCurve(
                    to: CGPoint(x: x, y: y - h * 0.18),
                    control: CGPoint(x: x - span * 0.68, y: y + 6)
                )
                roof.addQuadCurve(
                    to: CGPoint(x: x + span, y: y - 10),
                    control: CGPoint(x: x + span * 0.68, y: y + 6)
                )
                roof.addLine(to: CGPoint(x: x + span * 0.7, y: y + 4))
                roof.addLine(to: CGPoint(x: x - span * 0.7, y: y + 4))
                roof.closeSubpath()
                context.fill(roof, with: .color(ink))
                context.stroke(
                    roof,
                    with: .color(gold.opacity(0.72)),
                    lineWidth: 0.8
                )
            }
        }
        .accessibilityHidden(true)
    }
}
