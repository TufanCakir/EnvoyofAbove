//
//  VectorIcon.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

enum IconTool: String, Codable, CaseIterable {
    case select, pen, line, rectangle, circle, ellipse, triangle, polygon,
        bezier, eraser

    var symbol: String {
        switch self {
        case .select: "cursorarrow"
        case .pen: "pencil"
        case .line: "line.diagonal"
        case .rectangle: "rectangle"
        case .circle: "circle"
        case .ellipse: "oval"
        case .triangle: "triangle"
        case .polygon: "hexagon"
        case .bezier: "point.topleft.down.to.point.bottomright.curvepath"
        case .eraser: "eraser"
        }
    }
}

enum IconMaterial: String, Codable, CaseIterable {
    case solid, linear, radial, gold, silver, iron, crystal, cloth, hellfire
}

struct IconPaint: Codable, Equatable {
    var material: IconMaterial = .gold
    var fill = "#E7BC72"
    var end = "#721A29"
    var stroke = "#301920"
    var width = 0.6
    var opacity = 1.0
    var filled = true
    var look = ArtworkLook.hellfire.rawValue

    static func color(_ hex: String) -> Color {
        let n = Int(hex.dropFirst(), radix: 16) ?? 0
        return Color(
            red: Double(n >> 16) / 255,
            green: Double(n >> 8 & 255) / 255,
            blue: Double(n & 255) / 255
        )
    }
}

struct IconShape: Codable, Identifiable, Equatable {
    var id = UUID()
    var tool: IconTool
    var points: [CGPoint]
    var paint: IconPaint
    var offset = CGPoint.zero
    var scale = 1.0
    var angle = 0.0
    var flipX = false
    var flipY = false
    var visible = true

    var open: Bool { tool == .pen || tool == .line || tool == .bezier }

    var geometry: Path {
        var path = Path()
        guard let a = points.first, let b = points.last else { return path }
        let rect = CGRect(x: a.x, y: a.y, width: b.x - a.x, height: b.y - a.y)
            .standardized
        switch tool {
        case .rectangle: path.addRect(rect)
        case .ellipse, .circle: path.addEllipse(in: rect)
        case .bezier:
            guard points.count == 4 else { return path }
            path.move(to: a)
            path.addCurve(to: b, control1: points[1], control2: points[2])
        default:
            path.addLines(points)
            if !open { path.closeSubpath() }
        }
        return path
    }

    var transform: CGAffineTransform {
        let box = geometry.boundingRect
        return CGAffineTransform(
            translationX: box.midX + offset.x,
            y: box.midY + offset.y
        )
        .rotated(by: angle * .pi / 180)
        .scaledBy(x: flipX ? -scale : scale, y: flipY ? -scale : scale)
        .translatedBy(x: -box.midX, y: -box.midY)
    }

    var path: Path { geometry.applying(transform) }

    func contains(_ point: CGPoint) -> Bool {
        let outline = path
        return (!open && paint.filled && outline.contains(point))
            || outline.strokedPath(
                StrokeStyle(lineWidth: max(2, paint.width * scale))
            ).contains(point)
    }
}

struct IconLayer: Identifiable, Codable, Equatable {
    var id = UUID()
    var name = "Layer 1"
    var visible = true
    var opacity = 1.0
    var shapes: [IconShape] = []
}

// Version 1 uses a 64-unit square viewBox, independent of the output pixel count.
struct VectorIcon: Identifiable, Codable, Equatable {
    static let sizes = [16, 32, 64, 128, 256, 512]
    var version = 1
    var id = UUID().uuidString
    var name = "Untitled"
    var size = 64
    var layers = [IconLayer()]

    func validated() throws -> Self {
        let shapes = layers.flatMap(\.shapes)
        guard version == 1, (1...2048).contains(size), !id.isEmpty,
            !name.isEmpty,
            (1...128).contains(layers.count), shapes.count <= 4096,
            Set(layers.map(\.id)).count == layers.count,
            Set(shapes.map(\.id)).count == shapes.count,
            layers.allSatisfy({ (0...1).contains($0.opacity) }),
            shapes.reduce(0, { $0 + $1.points.count }) <= 100_000
        else {
            throw CocoaError(.fileReadCorruptFile)
        }
        for s in shapes {
            let p = s.paint
            guard s.tool != .select, s.tool != .eraser, s.points.count >= 2,
                s.tool != .bezier || s.points.count == 4,
                s.tool != .circle
                    || abs(
                        abs(s.points[0].x - s.points[1].x)
                            - abs(s.points[0].y - s.points[1].y)
                    ) < 0.0001,
                (0.05...20).contains(s.scale), abs(s.angle) <= 360,
                (0...1).contains(p.opacity), (0...64).contains(p.width),
                ArtworkLook(rawValue: p.look) != nil,
                [p.fill, p.stroke, p.end].allSatisfy({
                    $0.count == 7 && $0.first == "#"
                        && $0.dropFirst().allSatisfy(\.isHexDigit)
                }),
                (s.points + [s.offset]).allSatisfy({
                    abs($0.x) <= 4096 && abs($0.y) <= 4096
                })
            else {
                throw CocoaError(.fileReadCorruptFile)
            }
        }
        return self
    }
}
