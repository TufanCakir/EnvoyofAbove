//
//  PrinceDrawing.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 17.12.26.
//

import SwiftUI

@MainActor @Observable
final class PrinceAppearance {
    static let shared = PrinceAppearance()
    private static let url = URL.applicationSupportDirectory.appending(
        path: "player.json"
    )
    let original: PlayerArtwork?
    private(set) var current: PlayerArtwork?

    private init() {
        original = try? PlayerArtwork.read(GameJSON.player.data())
        current =
            (try? PlayerArtwork.studioArtwork(
                Data(contentsOf: Self.url),
                base: original
            )) ?? original
    }

    func apply(_ artwork: PlayerArtwork) throws {
        if artwork == original {
            if FileManager.default.fileExists(atPath: Self.url.path) {
                try FileManager.default.removeItem(at: Self.url)
            }
        } else {
            try FileManager.default.createDirectory(
                at: Self.url.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            try artwork.data().write(to: Self.url, options: .atomic)
        }
        current = artwork
    }
}

struct PrinceDrawing {
    let artwork: PlayerArtwork
    private let groups: [PlayerArtwork.Group: [PlayerArtwork.Layer]]
    private let paints: [String: Gradient]

    init(_ artwork: PlayerArtwork) {
        self.artwork = artwork
        let normalized = artwork.layers.map { layer in
            var result = layer.scaled(
                from: artwork.size,
                to: CGSize(width: 320, height: 480)
            )
            for i in result.points.indices { result.points[i].x -= 160 }
            return result
        }
        groups = Dictionary(grouping: normalized) { $0.group ?? .badge }
        paints = artwork.colors.mapValues { stops in
            Gradient(colors: stops.map { Color(hex: $0) })
        }
    }

    @MainActor
    func image(portrait: Bool = false, thinking: Bool = false, scale: CGFloat)
        -> UIImage?
    {
        let canvas = Canvas { context, size in
            draw(
                in: context,
                size: size,
                portrait: portrait,
                thinking: thinking,
                time: 0
            )
        }
        .frame(width: portrait ? 480 : 320, height: portrait ? 400 : 480)
        let renderer = ImageRenderer(content: canvas)
        renderer.scale = scale
        return renderer.uiImage
    }

    func draw(
        in context: GraphicsContext,
        size: CGSize,
        portrait: Bool,
        thinking: Bool,
        time: Double
    ) {
        var g = context
        let height: CGFloat = portrait ? 132 : 480
        let scale = min(
            size.width / (portrait ? 158.4 : 320),
            size.height / height
        )
        g.translateBy(x: size.width / 2, y: size.height - height * scale)
        g.scaleBy(x: scale, y: scale)
        if !portrait { render(.lowerBody, in: g, time: time) }

        let breath = 1.6 * sin(time * 1.4)
        g.translateBy(x: 0, y: breath)
        g.scaleBy(x: 1, y: 1 - breath / 238)
        render(.torso, in: g, time: time)
        render(.badge, in: g, time: time)
        g.translateBy(x: 0, y: 97)
        g.rotate(
            by: .degrees(thinking ? -8 + sin(time * 1.2) : 0.8 * sin(time))
        )
        g.translateBy(x: 0, y: -97)
        render(.head, in: g, time: time)
    }

    // Five angles from front to back. SpriteKit mirrors the three rightward views.
    @MainActor
    func walkingImage(angle: Int, frame: Int) -> UIImage? {
        let canvas = Canvas { context, _ in
            var g = context
            g.translateBy(x: 96, y: 0)
            g.scaleBy(x: 0.6, y: 0.6)
            drawWalker(in: g, angle: angle, frame: frame)
        }
        .frame(width: 192, height: 288)
        return ImageRenderer(content: canvas).uiImage
    }

    private func drawWalker(in context: GraphicsContext, angle: Int, frame: Int)
    {
        let yaw = CGFloat(angle) * .pi / 4
        let profile = sin(yaw)
        let depth = cos(yaw)
        let rear = angle >= 3
        let phase = CGFloat(frame) * .pi / 4
        let stride: CGFloat = frame < 0 ? 0 : cos(phase)
        let lift: CGFloat = frame < 0 ? 0 : sin(phase)
        let bounce = 7 * abs(lift)
        let width = 1 - 0.35 * profile
        var g = context

        func polygon(_ key: String, _ points: [CGPoint]) {
            guard let paint = paints[key] ?? paints["ink"] else { return }
            var path = Path()
            path.addLines(points)
            path.closeSubpath()
            let box = path.boundingRect
            g.fill(
                path,
                with: .linearGradient(
                    paint,
                    startPoint: CGPoint(x: box.minX, y: box.minY),
                    endPoint: CGPoint(x: box.maxX, y: box.midY)
                )
            )
        }

        func segment(
            _ key: String,
            _ a: CGPoint,
            _ b: CGPoint,
            _ top: CGFloat,
            _ bottom: CGFloat
        ) {
            let length = max(1, hypot(b.x - a.x, b.y - a.y))
            let x = (b.y - a.y) / length
            let y = (a.x - b.x) / length
            polygon(
                key,
                [
                    CGPoint(x: a.x - x * top, y: a.y - y * top),
                    CGPoint(x: a.x + x * top, y: a.y + y * top),
                    CGPoint(x: b.x + x * bottom, y: b.y + y * bottom),
                    CGPoint(x: b.x - x * bottom, y: b.y - y * bottom),
                ]
            )
        }

        func joint(_ key: String, _ center: CGPoint, radius: CGFloat) {
            guard let paint = paints[key] else { return }
            let box = CGRect(
                x: center.x - radius,
                y: center.y - radius,
                width: radius * 2,
                height: radius * 2
            )
            g.fill(
                Path(ellipseIn: box),
                with: .linearGradient(
                    paint,
                    startPoint: CGPoint(x: box.minX, y: box.midY),
                    endPoint: CGPoint(x: box.maxX, y: box.midY)
                )
            )
        }

        func leg(_ side: CGFloat) {
            let swing = stride * side
            let bent = max(0, -lift * side)
            let x = side * 31 * abs(depth)
            let hip = CGPoint(x: x, y: 226 - bounce)
            let knee = CGPoint(
                x: x + profile * (swing * 38 + bent * 44),
                y: 337 - 28 * bent - bounce - 12 * swing * depth
            )
            let foot = CGPoint(
                x: x + profile * swing * 83 + side * abs(depth) * 7,
                y: 443 - bent * 40 + depth * swing * 12
            )
            segment("trousers", hip, knee, 30, 21)
            segment(
                "trouserLight",
                CGPoint(x: hip.x - 19, y: hip.y),
                knee,
                5,
                1
            )
            joint("boots", knee, radius: 21)
            segment("boots", knee, foot, 23, 16)
            segment("trim", knee, CGPoint(x: knee.x, y: knee.y + 9), 23, 22)
            segment(
                "bootLight",
                CGPoint(x: knee.x - 14, y: knee.y + 10),
                foot,
                4,
                1
            )
            let toe = 22 * profile + 9 * side * abs(depth)
            polygon(
                "boots",
                [
                    CGPoint(x: foot.x - 16, y: foot.y - 10),
                    CGPoint(x: foot.x + 16, y: foot.y - 10),
                    CGPoint(x: foot.x + toe + 22, y: foot.y + 18),
                    CGPoint(x: foot.x + toe - 22, y: foot.y + 18),
                ]
            )
            segment(
                "sole",
                CGPoint(x: foot.x + toe - 22, y: foot.y + 18),
                CGPoint(x: foot.x + toe + 22, y: foot.y + 18),
                3,
                3
            )
        }

        func arm(_ side: CGFloat) {
            let swing = -side * stride
            let x = side * 56 * abs(depth) + side * 5 * swing * depth
            let shoulder = CGPoint(x: x, y: 125)
            let elbow = CGPoint(
                x: x + side * 12 + profile * swing * 41,
                y: 196 - abs(swing) * 10
            )
            let hand = CGPoint(
                x: x + side * 9 + profile * (22 + swing * 76),
                y: 260 - abs(swing) * 23 - max(0, swing) * 18
            )
            segment("cloth", shoulder, elbow, 23, 17)
            joint("cloth", elbow, radius: 17)
            segment("jacket", elbow, hand, 18, 12)
            joint("gloves", hand, radius: 12)
            segment(
                "gloves",
                hand,
                CGPoint(x: hand.x + 3, y: hand.y + 28),
                14,
                11
            )
            segment("trim", hand, CGPoint(x: hand.x, y: hand.y + 7), 15, 15)
            joint(
                artwork.shoulder ? "shoulder" : "jacket",
                shoulder,
                radius: 25
            )
            segment(
                artwork.shoulder ? "shoulder" : "jacket",
                CGPoint(x: x, y: 111),
                CGPoint(x: x, y: 151),
                23,
                26
            )
        }

        func cloak() {
            guard artwork.cape else { return }
            let trail = -profile * (frame < 0 ? 32 : 68) + lift * 9
            let edge = 87 * width
            polygon(
                "cape",
                [
                    CGPoint(x: -48, y: 118), CGPoint(x: 44, y: 118),
                    CGPoint(x: trail + edge, y: 391 + lift * 16),
                    CGPoint(x: trail, y: 366), CGPoint(x: trail - edge, y: 417),
                ]
            )
            polygon(
                "capeShadow",
                [
                    CGPoint(x: -32, y: 154), CGPoint(x: trail, y: 366),
                    CGPoint(x: trail - edge, y: 417),
                ]
            )
        }

        if !rear { cloak() }
        let near: CGFloat = profile > 0.5 || stride * depth >= 0 ? 1 : -1
        leg(-near)
        leg(near)
        g.translateBy(x: stride * 3, y: -bounce)
        if profile > 0.5 { arm(-near) }
        let upright = g
        g.scaleBy(x: width, y: 1)
        render(.walk, in: g, time: 0)
        render(rear ? .back : .front, in: g, time: 0)
        segment("sash", CGPoint(x: -48, y: 216), CGPoint(x: 48, y: 205), 14, 14)
        segment("trim", CGPoint(x: -48, y: 225), CGPoint(x: 48, y: 214), 3, 3)
        if !rear {
            let center = CGPoint(x: profile * 42, y: 160)
            segment("trim", CGPoint(x: -57, y: 117), center, 5, 3)
            segment("trim", CGPoint(x: 58, y: 116), center, 5, 3)
        }
        g = upright
        if rear { cloak() }
        g.scaleBy(x: width, y: 1)
        render(rear ? .backBadge : .badge, in: g, time: 0)
        g = upright
        if profile <= 0.5 { arm(-near) }
        arm(near)
        g.translateBy(x: profile * 9, y: 5)
        if angle <= 1 {
            g.scaleBy(x: 1 - profile * 0.2, y: 1)
            render(.head, in: g, time: 0)
        } else {
            render(angle == 2 ? .sideHead : .backHead, in: g, time: 0)
        }
    }

    private func render(
        _ group: PlayerArtwork.Group,
        in context: GraphicsContext,
        time: Double
    ) {
        for layer in groups[group] ?? [] {
            switch layer.part {
            case .crown where !artwork.crown, .cape where !artwork.cape,
                .shoulder where !artwork.shoulder:
                continue
            default: break
            }
            for side: CGFloat in layer.mirror == true ? [-1, 1] : [1] {
                var g = context
                g.scaleBy(x: side, y: 1)
                g.opacity *= layer.opacity ?? 1
                guard let gradient = paints[layer.paint] else { continue }
                var points = layer.points
                if layer.part == .cape {
                    for i in points.indices where points[i].y > 340 {
                        if side < 0 { points[i].y -= 50 }
                        if points[i].x > 80 {
                            points[i].x += 8 * sin(time * 0.95 + side)
                        }
                    }
                }
                var path = Path()
                if layer.curve == true {
                    path.move(to: points[0])
                    path.addCurve(
                        to: points[3],
                        control1: points[1],
                        control2: points[2]
                    )
                    path.addQuadCurve(to: points[5], control: points[4])
                } else {
                    path.addLines(points)
                }
                path.closeSubpath()
                let box = path.boundingRect
                g.fill(
                    path,
                    with: .linearGradient(
                        gradient,
                        startPoint: CGPoint(x: box.minX, y: box.minY),
                        endPoint: CGPoint(
                            x: box.maxX,
                            y: box.minY + box.height * 0.35
                        )
                    )
                )
            }
        }
    }
}
