//
//  CourtAttack.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 18.12.26.
//

import Foundation

#if SWIFT_PACKAGE
    @testable import EnvoyAudioCore
#endif

nonisolated struct CourtAttack: Codable, Equatable {
    enum Shape: String, Codable, CaseIterable {
        case beam, frost, ring, cross, line, blaze, fall, coin, twins, wheel
    }
    let shape: Shape
    let reach, radius, delay, rest: Double

    var valid: Bool {
        (150...420).contains(reach) && (20...70).contains(radius)
            && (0.65...3).contains(delay) && (0.4...4).contains(rest)
    }

    /// The telegraph and the later hit test share these immutable, world-space shapes.
    func areas(from origin: CGPoint, to target: CGPoint) -> [BossHazard] {
        let angle = atan2(target.y - origin.y, target.x - origin.x)
        func point(_ angle: Double, _ distance: Double, from center: CGPoint)
            -> CGPoint
        {
            CGPoint(
                x: center.x + cos(angle) * distance,
                y: center.y + sin(angle) * distance
            )
        }
        func lane(_ offset: Double, width: Double) -> BossHazard {
            let a = angle + offset
            return .lane(
                origin: origin,
                direction: .init(dx: cos(a), dy: sin(a)),
                length: reach,
                halfWidth: width
            )
        }
        switch shape {
        case .beam: return [lane(0, width: radius)]
        case .frost:
            return [-1.0, 0, 1].map {
                .circle(
                    center: point(
                        angle + .pi / 2,
                        $0 * radius * 2,
                        from: target
                    ),
                    radius: radius
                )
            }
        case .ring:
            return [
                .ring(center: origin, outer: reach, inner: reach * 0.6),
                .circle(center: origin, radius: radius),
            ]
        case .cross:
            return (0..<4).map {
                lane(Double($0) * .pi / 2, width: radius * 0.65)
            }
        case .line:
            return (1...4).map {
                .circle(
                    center: point(angle, Double($0) * reach / 4, from: origin),
                    radius: radius
                )
            }
        case .blaze:
            return [-0.52, 0, 0.52].map { lane($0, width: radius * 0.69) }
        case .fall: return [.circle(center: target, radius: radius * 1.8)]
        case .coin:
            return [
                .ring(center: target, outer: radius * 2.8, inner: radius),
                .circle(center: origin, radius: radius * 1.4),
            ]
        case .twins:
            return [-1.0, 1].map {
                .circle(
                    center: point(
                        angle + .pi / 2,
                        $0 * radius * 0.9,
                        from: target
                    ),
                    radius: radius * 1.25
                )
            }
        case .wheel:
            return (0..<6).map {
                lane(Double($0) * .pi / 3, width: radius * 0.42)
            }
        }
    }
}
