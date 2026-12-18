//
//  EnvoyEmberView.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 18.12.26.
//

import SwiftUI

struct EnvoyEmberView: View {

    var intensity: Double = 0.85
    var particleCount: Int = 90

    var configuration = ArtworkConfiguration()

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    @Environment(\.scenePhase)
    private var scenePhase

    // MARK: - Particle

    private struct Ember {
        let x: Double
        let speed: Double
        let phase: Double
        let radius: Double
        let drift: Double
        let frequency: Double
        let heatIndex: Int
    }

    // MARK: - Cache

    private static let paletteSize = 64

    private static let particles: [Ember] =
        (0..<300).map { index in

            let seed = Double(index)

            return Ember(
                x: random(seed + 48),
                speed: 0.06 + random(seed + 12) * 0.14,
                phase: random(seed + 24),
                radius: 0.5 + random(seed + 64) * 1.8,
                drift: 8 + random(seed + 32) * 24,
                frequency: 0.4 + random(seed + 72) * 1.2,
                heatIndex: Int(
                    random(seed + 96) * Double(paletteSize - 1)
                )
            )
        }

    private static let startTime = Date.now

    private var isPaused: Bool {
        reduceMotion || scenePhase != .active
    }

    private var palette: [Color] {

        (0..<Self.paletteSize).map { index in

            let heat = 0.4 + 0.6 * Double(index) / Double(Self.paletteSize - 1)

            return EnvoyFirePalette.color(
                heat: heat,
                configuration: configuration
            )
        }
    }

    // MARK: - Body

    var body: some View {

        let colors = palette

        let count = max(
            0,
            min(particleCount, Self.particles.count)
        )

        let brightness = min(
            max(intensity, 0),
            1
        )

        TimelineView(
            .animation(
                minimumInterval: nil,
                paused: isPaused
            )
        ) { timeline in

            let time =
                reduceMotion
                ? 0
                : timeline.date.timeIntervalSince(
                    Self.startTime
                )

            Canvas(
                opaque: false,
                colorMode: .linear,
                rendersAsynchronously: true
            ) { context, size in

                for particle in Self.particles.prefix(count) {

                    let cycle =
                        time * particle.speed + particle.phase

                    let progress = cycle - floor(cycle)

                    let drift =
                        sin(
                            time * particle.frequency + particle.phase * 2 * .pi
                        ) * particle.drift

                    let x = particle.x * size.width + drift
                    let y = size.height * (1 - progress)

                    let fade = sin(progress * .pi)
                    let opacity = fade * brightness

                    let diameter = particle.radius * 2

                    let rect = CGRect(
                        x: x - particle.radius,
                        y: y - particle.radius,
                        width: diameter,
                        height: diameter
                    )

                    context.fill(
                        Path(ellipseIn: rect),
                        with: .color(
                            colors[particle.heatIndex]
                                .opacity(opacity)
                        )
                    )
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Random

    private static func random(_ seed: Double) -> Double {

        let value =
            sin(seed * 127.1 + 311.7) * 43758.5453

        return value - floor(value)
    }
}

// MARK: - Preview

#Preview {
    ZStack {
        Color.black
            .ignoresSafeArea()

        EnvoyEmberView(
            intensity: 1,
            particleCount: 150
        )
    }
}
