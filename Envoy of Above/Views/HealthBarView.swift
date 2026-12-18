//
//  HealthBarView.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

struct HealthBarView: View {

    // MARK: - Environment

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    // MARK: - Configuration

    let health: CGFloat
    let maxHealth: CGFloat

    // MARK: - Theme

    private let gold = Color.envoyGold

    // MARK: - Values

    private var safeMaxHealth: CGFloat {
        maxHealth.isFinite ? max(0, maxHealth) : 0
    }

    private var safeHealth: CGFloat {
        health.isFinite
            ? min(max(health, 0), safeMaxHealth)
            : 0
    }

    private var progress: CGFloat {
        safeMaxHealth > 0
            ? safeHealth / safeMaxHealth
            : 0
    }

    private var isCritical: Bool {
        progress <= 0.25
    }

    private var healthColor: Color {
        isCritical ? .envoyDanger : .envoyHealth
    }

    // MARK: - Body

    var body: some View {
        HStack(spacing: 8) {

            GameIcon(id: "health")
                .frame(width: 28, height: 28)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                header
                vitalityBar
            }
        }
        .padding(6)
        .background(Color.envoySurface.opacity(0.9))
        .overlay {
            Rectangle()
                .strokeBorder(
                    isCritical
                        ? healthColor.opacity(0.5)
                        : gold.opacity(0.2),
                    lineWidth: 1
                )
        }
        .overlay {
            EnvoyMenuCorners()
                .stroke(gold.opacity(0.65), lineWidth: 1)
        }
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Vitality")
        .accessibilityValue(
            "\(safeHealth, specifier: "%.0f") of \(safeMaxHealth, specifier: "%.0f")"
        )
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 4) {

            Text(isCritical ? "CRITICAL" : "VITALITY")
                .font(
                    .system(
                        size: 9,
                        weight: .semibold,
                        design: .serif
                    )
                )
                .tracking(1.5)
                .foregroundStyle(
                    isCritical ? healthColor : gold
                )

            Spacer(minLength: 4)

            Text(
                "\(safeHealth, specifier: "%.0f") / \(safeMaxHealth, specifier: "%.0f")"
            )
            .font(
                .system(
                    size: 10,
                    weight: .medium,
                    design: .monospaced
                )
            )
            .monospacedDigit()
            .foregroundStyle(
                isCritical
                    ? healthColor
                    : Color.envoyTextPrimary
            )
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    // MARK: - Vitality Bar

    private var vitalityBar: some View {
        GeometryReader { geometry in

            let width = max(0, geometry.size.width - 4)

            ZStack(alignment: .leading) {

                Rectangle()
                    .fill(Color.envoyVoid)

                Rectangle()
                    .fill(
                        LinearGradient(
                            colors: [
                                healthColor,
                                Color.maroon,
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .frame(width: width * progress)
                    .padding(2)

                segmentMarkers
                    .padding(2)
            }
            .clipped()
            .overlay {
                Rectangle()
                    .strokeBorder(
                        gold.opacity(0.5),
                        lineWidth: 1
                    )
            }
        }
        .frame(height: 10)
        .animation(
            reduceMotion
                ? nil
                : .easeOut(duration: 0.18),
            value: progress
        )
    }

    // MARK: - Segments

    private var segmentMarkers: some View {
        GeometryReader { geometry in
            Path { path in
                for index in 1..<4 {

                    let x =
                        geometry.size.width
                        * CGFloat(index) / 4

                    path.move(
                        to: CGPoint(x: x, y: 0)
                    )

                    path.addLine(
                        to: CGPoint(
                            x: x,
                            y: geometry.size.height
                        )
                    )
                }
            }
            .stroke(
                Color.envoyVoid.opacity(0.65),
                lineWidth: 1
            )
        }
    }
}

// MARK: - Preview

#Preview("Compact Vitality") {
    VStack(spacing: 8) {
        HealthBarView(health: 100, maxHealth: 100)
        HealthBarView(health: 75, maxHealth: 100)
        HealthBarView(health: 50, maxHealth: 100)
        HealthBarView(health: 15, maxHealth: 100)
        HealthBarView(health: 0, maxHealth: 100)
    }
    .frame(width: 240)
    .padding(24)
    .background(Color.envoyVoid)
    .preferredColorScheme(.dark)
}
