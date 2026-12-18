//
//  EnergyBarView.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

struct EnergyBarView: View {

    // MARK: - Environment

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    // MARK: - Configuration

    let energy: Double
    let maxEnergy: Double

    // MARK: - Theme

    private let gold = Color.envoyGold

    // MARK: - Values

    private var safeMaxEnergy: Double {
        maxEnergy.isFinite ? max(0, maxEnergy) : 0
    }

    private var safeEnergy: Double {
        energy.isFinite
            ? min(max(energy, 0), safeMaxEnergy)
            : 0
    }

    private var progress: Double {
        safeMaxEnergy > 0
            ? safeEnergy / safeMaxEnergy
            : 0
    }

    private var isLowEnergy: Bool {
        progress <= 0.20
    }

    private var isDepleted: Bool {
        safeEnergy <= 0
    }

    private var statusText: String {
        if isDepleted {
            return "DEPLETED"
        }

        return isLowEnergy ? "LOW ENERGY" : "ENERGY"
    }

    private var statusColor: Color {
        isLowEnergy ? .envoyWarning : gold
    }

    // MARK: - Body

    var body: some View {
        HStack(spacing: 8) {

            GameIcon(id: "energy")
                .frame(width: 28, height: 28)
                .opacity(isDepleted ? 0.45 : 1)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                header
                energyBar
            }
        }
        .padding(6)
        .background(Color.envoySurface.opacity(0.9))
        .overlay {
            Rectangle()
                .strokeBorder(
                    isLowEnergy
                        ? statusColor.opacity(0.5)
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
        .accessibilityLabel("Energy")
        .accessibilityValue(
            "\(safeEnergy, specifier: "%.0f") of \(safeMaxEnergy, specifier: "%.0f")"
        )
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 4) {

            Text(statusText)
                .font(
                    .system(
                        size: 9,
                        weight: .semibold,
                        design: .serif
                    )
                )
                .tracking(1.5)
                .foregroundStyle(statusColor)

            Spacer(minLength: 4)

            Text(
                "\(safeEnergy, specifier: "%.0f") / \(safeMaxEnergy, specifier: "%.0f")"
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
                isLowEnergy
                    ? statusColor
                    : Color.envoyTextPrimary
            )
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    // MARK: - Energy Bar

    private var energyBar: some View {
        GeometryReader { geometry in

            let width = max(0, geometry.size.width - 4)

            ZStack(alignment: .leading) {

                Rectangle()
                    .fill(Color.envoyVoid)

                energyFill
                    .frame(width: width * CGFloat(progress))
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
                : .easeOut(duration: 0.15),
            value: progress
        )
    }

    // MARK: - Fill

    private var energyFill: some View {
        Rectangle()
            .fill(
                LinearGradient(
                    colors: [
                        Color.flameCore,
                        Color.moltenGold,
                        Color.envoyEnergy,
                        Color.envoyGoldDark,
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(.white.opacity(0.25))
                    .frame(height: 1)
            }
            .clipped()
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

// MARK: - Previews

#Preview("Compact Energy") {
    VStack(spacing: 8) {
        EnergyBarView(energy: 100, maxEnergy: 100)
        EnergyBarView(energy: 80, maxEnergy: 100)
        EnergyBarView(energy: 50, maxEnergy: 100)
        EnergyBarView(energy: 15, maxEnergy: 100)
        EnergyBarView(energy: 0, maxEnergy: 100)
    }
    .frame(width: 240)
    .padding(24)
    .background(Color.envoyVoid)
    .preferredColorScheme(.dark)
}

#Preview("Compact Combat HUD") {
    VStack(spacing: 5) {
        HealthBarView(
            health: 75,
            maxHealth: 100
        )

        EnergyBarView(
            energy: 80,
            maxEnergy: 100
        )
    }
    .frame(width: 240)
    .padding()
    .background(Color.envoyVoid)
    .preferredColorScheme(.dark)
}
