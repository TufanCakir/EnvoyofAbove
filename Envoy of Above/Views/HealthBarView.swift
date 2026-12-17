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
    private let muted = Color.envoyMuted

    // MARK: - Values

    private var safeMaxHealth: CGFloat {
        guard maxHealth.isFinite, maxHealth > 0 else {
            return 0
        }

        return maxHealth
    }

    private var safeHealth: CGFloat {
        guard health.isFinite else { return 0 }

        return min(max(health, 0), safeMaxHealth)
    }

    private var progress: CGFloat {
        guard safeMaxHealth > 0 else { return 0 }

        return safeHealth / safeMaxHealth
    }

    private var isCritical: Bool {
        progress <= 0.25
    }

    private var healthColor: Color {
        isCritical ? .envoyDanger : .envoyHealth
    }

    // MARK: - Body

    var body: some View {
        HStack(spacing: 10) {
            healthIcon

            VStack(alignment: .leading, spacing: 6) {
                header
                vitalityBar
                footer
            }
        }
        .padding(8)
        .background {
            Rectangle()
                .fill(Color.envoySurface.opacity(0.9))
        }
        .overlay {
            Rectangle()
                .strokeBorder(
                    gold.opacity(0.2),
                    lineWidth: 1
                )
        }
        .overlay {
            EnvoyMenuCorners()
                .stroke(gold.opacity(0.65), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Vitality")
        .accessibilityValue(
            "\(safeHealth, specifier: "%.0f") of \(safeMaxHealth, specifier: "%.0f")"
        )
    }

    // MARK: - Icon

    private var healthIcon: some View {
        GameIcon(id: "health")
            .frame(width: 42, height: 42)
            .accessibilityHidden(true)
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 6) {
            Text("VITALITY")
                .font(
                    .system(
                        size: 10,
                        weight: .semibold,
                        design: .serif
                    )
                )
                .tracking(2)
                .foregroundStyle(gold)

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
            .foregroundStyle(Color.envoyTextPrimary)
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

                vitalityFill
                    .frame(width: width * progress)
                    .padding(2)

                segmentMarkers
                    .padding(2)
            }
            .clipped()
            .overlay {
                Rectangle()
                    .strokeBorder(
                        gold.opacity(0.65),
                        lineWidth: 1
                    )
            }
        }
        .frame(height: 14)
        .animation(
            reduceMotion
                ? nil
                : .easeOut(duration: 0.18),
            value: progress
        )
    }

    // MARK: - Fill

    private var vitalityFill: some View {
        Rectangle()
            .fill(
                LinearGradient(
                    colors: [
                        healthColor,
                        healthColor.opacity(0.85),
                        Color.maroon,
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(Color.white.opacity(0.25))
                    .frame(height: 1)
            }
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
        .allowsHitTesting(false)
    }

    // MARK: - Footer

    private var footer: some View {
        HStack(spacing: 4) {
            Text(isCritical ? "CRITICAL" : "LIFE FORCE")
                .font(
                    .system(
                        size: 8,
                        weight: .medium,
                        design: .monospaced
                    )
                )
                .tracking(1.5)
                .foregroundStyle(
                    isCritical ? healthColor : muted
                )

            Spacer(minLength: 4)

            Text("\(progress * 100, specifier: "%.0f")%")
                .font(.system(size: 9, design: .monospaced))
                .monospacedDigit()
                .foregroundStyle(
                    isCritical ? healthColor : gold
                )
        }
    }
}

// MARK: - Preview

#Preview("Vitality States") {
    VStack(spacing: 16) {
        HealthBarView(health: 100, maxHealth: 100)

        HealthBarView(health: 75, maxHealth: 100)

        HealthBarView(health: 50, maxHealth: 100)

        HealthBarView(health: 15, maxHealth: 100)

        HealthBarView(health: 0, maxHealth: 100)
    }
    .frame(width: 260)
    .padding(24)
    .background(Color.envoyVoid)
    .preferredColorScheme(.dark)
}
