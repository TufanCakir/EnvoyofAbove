//
//  PrinceDrawing.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

struct PrinceDrawing {
    let time: Double
    let thinking: Bool

    private typealias Point = (CGFloat, CGFloat)
    private typealias Paint = GraphicsContext.Shading

    private func pigment(_ hex: Int) -> Color {
        Color(
            red: Double(hex >> 16) / 255,
            green: Double(hex >> 8 & 255) / 255,
            blue: Double(hex & 255) / 255
        )
    }

    private func satin(_ colors: [Int], _ a: Point, _ b: Point) -> Paint {
        .linearGradient(
            Gradient(colors: colors.map(pigment)),
            startPoint: CGPoint(x: a.0, y: a.1),
            endPoint: CGPoint(x: b.0, y: b.1)
        )
    }

    private func shape(_ g: GraphicsContext, _ paint: Paint, _ points: Point...)
    {
        var path = Path()
        path.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
        path.closeSubpath()
        g.fill(path, with: paint)
    }

    private func glow(
        _ g: GraphicsContext,
        _ color: Color,
        _ x: CGFloat,
        _ y: CGFloat,
        _ r: CGFloat
    ) {
        g.fill(
            Path(
                ellipseIn: CGRect(
                    x: x - r,
                    y: y - r,
                    width: 2 * r,
                    height: 2 * r
                )
            ),
            with: .radialGradient(
                Gradient(colors: [color, color.opacity(0)]),
                center: CGPoint(x: x, y: y),
                startRadius: 0,
                endRadius: r
            )
        )
    }

    private var gold: Paint {
        satin(
            [0x633515, 0xffdf8d, 0x996028, 0xffedb5, 0xa06023],
            (0, 100),
            (66, 122)
        )
    }

    private var velvet: Paint {
        satin(
            [0x110916, 0x7d1428, 0x310815, 0x9b2633, 0x210611],
            (14, 140),
            (95, 132)
        )
    }

    func draw(in context: GraphicsContext, size: CGSize, portrait: Bool) {
        var g = context
        let scale = min(
            size.width / (portrait ? 174 : 320),
            size.height / (portrait ? 145 : 500)
        )
        g.translateBy(x: size.width / 2, y: 0)
        g.scaleBy(x: scale, y: scale)
        glow(g, pigment(0xa63620).opacity(0.65), 0, 88, 123)
        for radius: CGFloat in [62, 66] {
            let ring = CGRect(
                x: -radius,
                y: 79 - radius,
                width: radius * 2,
                height: radius * 2
            )
            g.stroke(
                Path(ellipseIn: ring),
                with: .color(pigment(0xeeb667).opacity(0.58)),
                lineWidth: 0.7
            )
        }
        if !portrait {
            var floor = g
            floor.translateBy(x: 0, y: 472)
            floor.scaleBy(x: 1, y: 0.16)
            glow(floor, .black, 0, 0, 155)
        }

        // Anchor the boots while the shoulders rise with each breath.
        let breath = sin(time * 1.24)
        g.translateBy(x: 0, y: breath * 2)
        g.scaleBy(x: 1, y: 1 - breath * 2 / 470)
        for side: CGFloat in [-1, 1] {
            var half = g
            half.scaleBy(x: side, y: 1)
            costume(
                half,
                drift: 6 * sin(time * 0.86 + side),
                portrait: portrait
            )
        }
        for y: CGFloat in [126, 201] where !portrait || y < 145 {
            shape(g, gold, (0, y - 12), (9, y), (0, y + 16), (-9, y))
            shape(
                g,
                satin([0xff3941, 0xc4081a, 0x390518], (-4, y - 5), (4, y + 6)),
                (0, y - 8),
                (5, y),
                (0, y + 10),
                (-5, y)
            )
        }
        g.translateBy(
            x: sin(time * 0.69),
            y: thinking ? 3 + sin(time * 1.9) : 0
        )
        g.translateBy(x: 0, y: 93)
        g.rotate(
            by: .degrees(
                thinking ? -6 + 1.6 * sin(time * 1.5) : sin(time * 0.71)
            )
        )
        g.translateBy(x: 0, y: -93)
        head(g)
    }

    private func costume(_ g: GraphicsContext, drift: CGFloat, portrait: Bool) {
        let silk = satin(
            [0x090912, 0x31303e, 0x10101b, 0x040409, 0x282736],
            (0, 150),
            (70, 161)
        )
        if !portrait {
            let hem = 143 + drift
            shape(
                g,
                velvet,
                (-1, 114),
                (53, 115),
                (hem, 465),
                (80, 459),
                (0, 472)
            )
            shape(
                g,
                silk,
                (0, 220),
                (36, 240),
                (32, 440),
                (48, 467),
                (45, 474),
                (12, 474),
                (0, 340)
            )
            shape(
                g,
                silk,
                (46, 119),
                (74, 130),
                (81, 265),
                (hem, 465),
                (hem - 27, 458),
                (81, 438),
                (44, 284)
            )
            for i in 0..<4 {
                let x = hem - CGFloat(i) * 14
                shape(
                    g,
                    .color(.black.opacity(0.48)),
                    (63, 199),
                    (x, 459),
                    (x - 10, 453)
                )
            }
            shape(g, gold, (78, 263), (hem, 465), (hem - 3, 463))
            shape(g, silk, (-1, 185), (37, 181), (66, 396), (18, 430), (0, 310))
            shape(g, velvet, (1, 212), (18, 430), (25, 425))
            shape(g, gold, (3, 215), (18, 430), (20, 427))
            shape(
                g,
                silk,
                (42, 132),
                (72, 128),
                (65, 221),
                (52, 259),
                (36, 252),
                (46, 199)
            )
            shape(g, gold, (38, 237), (57, 244), (55, 250), (37, 242))
            shape(
                g,
                silk,
                (38, 245),
                (54, 252),
                (50, 271),
                (40, 284),
                (34, 266)
            )
        }
        shape(g, silk, (-1, 93), (49, 102), (58, 135), (34, 199), (-1, 211))
        shape(g, velvet, (0, 129), (41, 77), (47, 107), (26, 153), (0, 189))
        shape(g, gold, (0, 129), (41, 77), (37, 87))
        shape(
            g,
            silk,
            (0, 132),
            (51, 101),
            (78, 116),
            (69, 145),
            (32, 149),
            (0, 194)
        )
        shape(g, gold, (0, 133), (51, 101), (77, 115), (51, 105))
        shape(g, gold, (0, 193), (32, 148), (70, 143), (32, 151))
        for i in 0..<3 {
            var chain = Path()
            chain.move(to: CGPoint(x: 4, y: 126))
            chain.addQuadCurve(
                to: CGPoint(x: 57, y: 116),
                control: CGPoint(x: 33, y: 151 + CGFloat(i) * 10)
            )
            g.stroke(chain, with: gold, lineWidth: 1.1)
        }
        shape(g, gold, (57, 106), (65, 116), (57, 129), (49, 116))
        shape(g, velvet, (57, 110), (61, 116), (57, 123), (53, 116))
    }

    private func head(_ g: GraphicsContext) {
        let skin = satin(
            [0xf5bd85, 0xb47c65, 0x68434a, 0x301e2b, 0x120f1c],
            (-24, 81),
            (20, 69)
        )
        let shadow = Paint.color(.black.opacity(0.52))
        shape(g, shadow, (-17, 79), (17, 79), (15, 107), (0, 122), (-15, 107))
        shape(
            g,
            skin,
            (-22, 50),
            (20, 50),
            (20, 78),
            (15, 92),
            (4, 101),
            (-4, 101),
            (-17, 90),
            (-22, 72)
        )
        shape(g, shadow, (-22, 52), (21, 52), (19, 79), (6, 74), (-18, 77))
        shape(g, .color(.white.opacity(0.19)), (-17, 77), (-6, 79), (-15, 84))
        shape(g, shadow, (0, 72), (5, 85), (-3, 85), (0, 83))
        shape(g, shadow, (-7, 90), (0, 89), (7, 90), (0, 92))
        let gaze = thinking ? 2.2 : 1.15 * sin(time * 0.94)
        for side: CGFloat in [-1, 1] {
            var h = g
            h.scaleBy(x: side, y: 1)
            let hair = satin(
                [0x06050d, 0x302536, 0x0b0913, 0x53333a],
                (15, 66),
                (32, 64)
            )
            shape(
                h,
                hair,
                (12, 50),
                (26, 48),
                (29, 86),
                (36, 104),
                (23, 98),
                (18, 77),
                (21, 93),
                (15, 66)
            )
            shape(h, shadow, (3, 71), (13, 67), (17, 69), (5, 73))
            shape(
                h,
                .color(pigment(0xd99756)),
                (4, 75),
                (15, 73),
                (11, 76),
                (6, 76)
            )
            let x = 9 + side * gaze
            let y: CGFloat = thinking ? 75.4 : 74.6
            glow(h, .orange.opacity(0.65), x, y, 6)
            glow(h, .white, x, y, 2.3)
            let sheen = 32 * sin(time * 0.76) * side
            let crown = satin(
                [0x77411b, 0xe3a344, 0xfff2ba, 0xb7792c, 0x663617],
                (sheen - 24, 38),
                (sheen + 24, 46)
            )
            shape(
                h,
                crown,
                (-0.3, 5),
                (10, 39),
                (19, 17),
                (21, 43),
                (35, 28),
                (25, 59),
                (-0.3, 65)
            )
            shape(h, shadow, (0, 8), (10, 39), (0, 53))
            shape(h, shadow, (19, 21), (21, 44), (15, 50))
            shape(h, shadow, (0, 54), (27, 47), (25, 56), (0, 62))
            shape(h, crown, (0, 56), (27, 49), (26, 52), (0, 60))
            shape(
                h,
                .color(pigment(0xffdf8d)),
                (0, 63),
                (25, 57),
                (24, 59),
                (0, 66)
            )
        }
        shape(g, gold, (0, 32), (8, 52), (0, 69), (-8, 52))
        shape(
            g,
            satin([0xff4249, 0xc00618, 0x390719], (-4, 45), (4, 58)),
            (0, 39),
            (5, 52),
            (0, 63),
            (-5, 52)
        )
        glow(g, .yellow.opacity(0.38), 23 * sin(time * 0.76), 53, 8)
    }
}
