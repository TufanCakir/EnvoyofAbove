//
//  EnvoySigil.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 15.12.26.
//

import SwiftUI

nonisolated struct EnvoySigil: Shape {
    func path(in rect: CGRect) -> Path {
        // Fit the 100 × 100 drawing into the available space without stretching it.
        let scale = min(rect.width, rect.height) / 100
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(
                x: rect.midX + (x - 50) * scale,
                y: rect.midY + (y - 50) * scale
            )
        }

        var path = Path()
        func move(_ x: CGFloat, _ y: CGFloat) { path.move(to: point(x, y)) }
        func line(_ x: CGFloat, _ y: CGFloat) { path.addLine(to: point(x, y)) }
        func curve(_ x: CGFloat, _ y: CGFloat, _ cx: CGFloat, _ cy: CGFloat) {
            path.addQuadCurve(to: point(x, y), control: point(cx, cy))
        }

        // Forked left stroke
        move(5, 15)
        line(18, 24)
        line(17, 20)
        line(22, 29)
        line(30, 13)
        curve(20, 40, 31, 33)
        line(18, 46)
        line(32, 38)
        line(25, 50)
        line(28, 49)
        line(6, 68)
        line(13, 48)
        line(4, 42)
        line(15, 43)
        curve(5, 15, 19, 30)
        path.closeSubpath()

        // Central flame
        move(32, 12)
        curve(41, 52, 48, 23)
        curve(53, 24, 35, 32)
        curve(51, 61, 43, 35)
        line(47, 58)
        line(44, 64)
        curve(32, 12, 24, 54)
        path.closeSubpath()

        // Crown and descending diagonal
        move(49, 32)
        line(65, 20)
        line(63, 16)
        line(81, 8)
        line(76, 19)
        line(80, 18)
        line(68, 28)
        line(88, 20)
        line(74, 44)
        line(96, 29)
        curve(46, 67, 91, 51)
        line(58, 55)
        line(55, 55)
        line(66, 47)
        line(78, 32)
        line(54, 42)
        line(60, 33)
        path.closeSubpath()

        move(55, 50)
        line(60, 43)
        line(73, 38)
        line(68, 44)
        path.closeSubpath()

        // Two tapered brush sweeps
        move(29, 62)
        curve(85, 49, 46, 79)
        line(77, 65)
        line(81, 62)
        curve(29, 62, 49, 91)
        path.closeSubpath()

        move(31, 80)
        curve(82, 64, 53, 91)
        line(77, 77)
        line(80, 75)
        curve(43, 94, 70, 93)
        line(52, 90)
        curve(31, 80, 40, 90)
        path.closeSubpath()
        return path
    }
}

struct EnvoyFireLogo: View {

    var look: ArtworkLook = .hellfire
    var scale: Double = 0.87
    var rotation: Double = 0
    var seed: Int = 42
    var transparent: Bool = true

    private var configuration: ArtworkConfiguration {

        var config = ArtworkConfiguration()

        config.preset = .logo
        config.look = look
        config.effects = look.settings
        config.seed = seed

        config.showLogo = true
        config.showTitle = false
        config.showBackground = !transparent
        config.showSparks = false

        config.transparentBackground = transparent

        config.logoScale = scale
        config.logoRotation = rotation

        return config
    }

    var body: some View {

        EnvoyArtworkView(
            configuration: configuration
        )
        .aspectRatio(1, contentMode: .fit)
    }
}

#Preview {
    EnvoyFireLogo().frame(width: 340, height: 340).background(
        Color.envoyBackground
    )
}
