//
//  EnvoyAudioSigil.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

struct EnvoyAudioSigil: View {

    var color: Color = EnvoyMenuTheme.gold

    var secondaryColor: Color = EnvoyMenuTheme.gold

    var isActive = false

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    var body: some View {

        TimelineView(
            .animation(
                minimumInterval: 1.0 / 24.0,
                paused: !isActive || reduceMotion
            )
        ) { timeline in

            let spectrum =
                isActive ? EnvoyAudioEngine.shared.reading.spectrum : []

            Canvas { context, size in

                let center = CGPoint(
                    x: size.width / 2,
                    y: size.height / 2
                )

                let radius =
                    min(
                        size.width,
                        size.height
                    ) * 0.42

                drawRings(
                    context,
                    center: center,
                    radius: radius
                )

                drawTicks(
                    context,
                    center: center,
                    radius: radius
                )

                drawDiamond(
                    context,
                    center: center,
                    radius: radius * 1.08
                )

                drawWaveform(
                    context,
                    center: center,
                    radius: radius,
                    spectrum: spectrum
                )
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Rings

    private func drawRings(
        _ context: GraphicsContext,
        center: CGPoint,
        radius: CGFloat
    ) {

        for scale: CGFloat in [1, 0.86, 0.65] {

            let r = radius * scale

            let rect = CGRect(
                x: center.x - r,
                y: center.y - r,
                width: r * 2,
                height: r * 2
            )

            context.stroke(
                Path(ellipseIn: rect),
                with: .color(color.opacity(0.3)),
                lineWidth: 0.75
            )
        }
    }

    // MARK: - Radial Ticks

    private func drawTicks(
        _ context: GraphicsContext,
        center: CGPoint,
        radius: CGFloat
    ) {

        for index in 0..<48 {

            let angle =
                Double(index) / 48 * .pi * 2

            let outer = radius

            let inner = radius * (index.isMultiple(of: 4) ? 0.91 : 0.96)

            var path = Path()

            path.move(
                to: CGPoint(
                    x: center.x + CGFloat(cos(angle)) * inner,
                    y: center.y + CGFloat(sin(angle)) * inner
                )
            )

            path.addLine(
                to: CGPoint(
                    x: center.x + CGFloat(cos(angle)) * outer,
                    y: center.y + CGFloat(sin(angle)) * outer
                )
            )

            context.stroke(
                path,
                with: .color(color.opacity(0.65)),
                lineWidth: 0.75
            )
        }
    }

    // MARK: - Diamond

    private func drawDiamond(
        _ context: GraphicsContext,
        center: CGPoint,
        radius: CGFloat
    ) {

        let points = [

            CGPoint(
                x: center.x,
                y: center.y - radius
            ),

            CGPoint(
                x: center.x + radius,
                y: center.y
            ),

            CGPoint(
                x: center.x,
                y: center.y + radius
            ),

            CGPoint(
                x: center.x - radius,
                y: center.y
            ),
        ]

        var path = Path()

        path.move(to: points[0])

        for point in points.dropFirst() {

            path.addLine(to: point)
        }

        path.closeSubpath()

        context.stroke(
            path,
            with: .color(color.opacity(0.55)),
            lineWidth: 0.75
        )

        for point in points {

            var marker = Path()

            marker.move(
                to: CGPoint(
                    x: point.x,
                    y: point.y - 3
                )
            )

            marker.addLine(
                to: CGPoint(
                    x: point.x + 3,
                    y: point.y
                )
            )

            marker.addLine(
                to: CGPoint(
                    x: point.x,
                    y: point.y + 3
                )
            )

            marker.addLine(
                to: CGPoint(
                    x: point.x - 3,
                    y: point.y
                )
            )

            marker.closeSubpath()

            context.fill(
                marker,
                with: .color(color)
            )
        }
    }

    // MARK: - Waveform

    private func drawWaveform(
        _ context: GraphicsContext,
        center: CGPoint,
        radius: CGFloat,
        spectrum: [Float]
    ) {

        let count = spectrum.count
        guard count > 1 else { return }

        let width = radius * 1.65

        let spacing = width / CGFloat(count)

        for index in 0..<count {

            let position =
                Double(index) / Double(count - 1)

            let amplitude = CGFloat(spectrum[index])

            let height =
                radius * CGFloat(amplitude)

            let rect = CGRect(
                x: center.x - width / 2 + CGFloat(index) * spacing,
                y: center.y - height / 2,
                width: max(1, spacing * 0.5),
                height: height
            )

            context.fill(
                Path(rect),
                with: .color(
                    position < 0.5
                        ? color
                        : secondaryColor
                )
            )
        }
    }
}

#Preview {

    ZStack {

        Color.envoyBackground
            .ignoresSafeArea()

        EnvoyAudioSigil(
            secondaryColor: .audioSecondary,
            isActive: true
        )
        .frame(width: 240, height: 240)
    }
}
