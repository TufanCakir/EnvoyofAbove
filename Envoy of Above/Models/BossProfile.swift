//
//  BossProfile.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 17.12.26.
//

// Combat patterns adapted from Phantom Form for the unprojected EoA dungeon grid.
import CoreGraphics
import Foundation

nonisolated enum BossHazard {
    case circle(center: CGPoint, radius: CGFloat)
    case ring(center: CGPoint, outer: CGFloat, inner: CGFloat)
    case lane(
        origin: CGPoint,
        direction: CGVector,
        length: CGFloat,
        halfWidth: CGFloat
    )

    var origin: CGPoint {
        switch self {
        case .circle(let center, _), .ring(let center, _, _): center
        case .lane(let origin, _, _, _): origin
        }
    }

    func contains(_ point: CGPoint) -> Bool {
        let dx = point.x - origin.x
        let dy = point.y - origin.y
        switch self {
        case .circle(_, let radius):
            return hypot(dx, dy) <= radius
        case .ring(_, let outer, let inner):
            return (inner...outer).contains(hypot(dx, dy))
        case .lane(_, let direction, let length, let halfWidth):
            let along = dx * direction.dx + dy * direction.dy
            let across = abs(dx * direction.dy - dy * direction.dx)
            return (0...length).contains(along) && across <= halfWidth
        }
    }

    var path: CGPath {
        let path = CGMutablePath()

        func append(_ points: [CGPoint]) {
            path.addLines(between: points)
            path.closeSubpath()
        }

        func circle(_ center: CGPoint, radius: CGFloat, winding: CGFloat = 1)
            -> [CGPoint]
        {
            (0..<48).map { index in
                let angle = CGFloat(index) * .pi / 24 * winding
                return CGPoint(
                    x: center.x + cos(angle) * radius,
                    y: center.y + sin(angle) * radius
                )
            }
        }

        switch self {
        case .circle(let center, let radius):
            append(circle(center, radius: radius))
        case .ring(let center, let outer, let inner):
            append(circle(center, radius: outer))
            append(circle(center, radius: inner, winding: -1))
        case .lane(let origin, let direction, let length, let halfWidth):
            let end = CGPoint(
                x: origin.x + direction.dx * length,
                y: origin.y + direction.dy * length
            )
            let normal = CGVector(
                dx: -direction.dy * halfWidth,
                dy: direction.dx * halfWidth
            )
            append([
                CGPoint(x: origin.x + normal.dx, y: origin.y + normal.dy),
                CGPoint(x: end.x + normal.dx, y: end.y + normal.dy),
                CGPoint(x: end.x - normal.dx, y: end.y - normal.dy),
                CGPoint(x: origin.x - normal.dx, y: origin.y - normal.dy),
            ])
        }

        return path
    }
}

nonisolated struct BossProfile: Decodable, Equatable {
    enum Pattern: String, Decodable {
        case pulse, ring, beam
    }

    struct Attack: Decodable, Equatable {
        let pattern: Pattern
        let range: Double
        let windup: Double
        let cooldown: Double
        var width: Double? = nil

        var isValid: Bool {
            (20...500).contains(range) && (0.50...5).contains(windup)
                && (0.40...10).contains(cooldown)
                && (width.map { (8...140).contains($0) } ?? true)
                && (pattern != .ring || (width ?? 20) < range)
        }
    }

    struct Phase: Decodable, Equatable {
        let atOrBelowHealth: Double
        let attacks: [Attack]
    }

    let phases: [Phase]

    func attacks(healthFraction: Double) -> [Attack] {
        phases.last { healthFraction <= $0.atOrBelowHealth }?.attacks ?? []
    }

    var isValid: Bool {
        return phases.first?.atOrBelowHealth == 1
            && phases.allSatisfy {
                (0...1).contains($0.atOrBelowHealth) && !$0.attacks.isEmpty
                    && $0.attacks.allSatisfy(\.isValid)
            }
            && zip(phases, phases.dropFirst()).allSatisfy {
                $0.atOrBelowHealth > $1.atOrBelowHealth
            }
    }
}
