//
//  CombatButton.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

struct CombatButton: View {

    // MARK: - Dependencies

    let attack: AttackDefinition
    let combat: CombatManager
    let action: () -> Void

    // MARK: - Configuration

    var size: CGFloat = 76

    private let gold = EnvoyMenuTheme.gold

    // MARK: - Combat State

    private var isReady: Bool {
        combat.canAttack(attack.id)
    }

    private var remaining: Double {
        max(
            0,
            Double(combat.cooldownRemaining(for: attack.id))
        )
    }

    private var isCoolingDown: Bool {
        remaining > 0
    }

    private var progress: CGFloat {
        let value = CGFloat(
            combat.cooldownProgress(for: attack)
        )

        guard value.isFinite else { return 0 }

        return min(1, max(0, value))
    }

    private var isHeavyAttack: Bool {
        attack.energyCost > 0
    }

    private var accent: Color {
        if isCoolingDown {
            return gold
        }

        return isReady ? gold : Color.envoyMuted
    }

    // MARK: - Body

    var body: some View {
        Button {
            guard isReady else { return }
            action()
        } label: {
            VStack(spacing: 8) {
                combatSurface
                attackLabel
            }
            .frame(width: max(44, size))
            .contentShape(Rectangle())
        }
        .buttonStyle(GameControlButtonStyle())
        .disabled(!isReady)
        .accessibilityLabel(attack.name)
        .accessibilityValue(accessibilityStatus)
        .accessibilityHint(
            "Energy cost: \(attack.energyCost.formatted())"
        )
    }

    // MARK: - Combat Surface

    private var combatSurface: some View {
        ZStack {
            background
            frameDecoration
            attackIcon

            if isCoolingDown {
                cooldownOverlay
            } else if !isReady {
                unavailableOverlay
            }
        }
        .frame(width: size, height: size)
        .overlay(alignment: .bottom) {
            energyIndicator
                .offset(y: 4)
        }
        .accessibilityHidden(true)
    }

    // MARK: - Background

    private var background: some View {
        Rectangle()
            .fill(
                LinearGradient(
                    colors: [
                        Color.envoyElevated,
                        Color.envoySurface,
                        Color.envoyVoid,
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .overlay {
                Rectangle()
                    .fill(
                        RadialGradient(
                            colors: [
                                isHeavyAttack
                                    ? Color.infernalHellfire.opacity(0.20)
                                    : gold.opacity(0.10),
                                .clear,
                            ],
                            center: .center,
                            startRadius: 0,
                            endRadius: size * 0.7
                        )
                    )
            }
    }

    // MARK: - Frame

    private var frameDecoration: some View {
        ZStack {
            Rectangle()
                .strokeBorder(
                    Color.envoyBorder,
                    lineWidth: 1
                )

            Rectangle()
                .strokeBorder(
                    accent.opacity(0.25),
                    lineWidth: 0.5
                )
                .padding(4)

            EnvoyMenuCorners()
                .stroke(
                    accent,
                    lineWidth: 1.5
                )
        }
        .allowsHitTesting(false)
    }

    // MARK: - Attack Icon

    private var attackIcon: some View {
        GameIcon(id: attack.iconID)
            .frame(
                width: size * 0.62,
                height: size * 0.62
            )
            .offset(y: -3)
            .saturation(isReady ? 1 : 0.3)
            .opacity(isReady ? 1 : 0.35)
            .allowsHitTesting(false)
    }

    // MARK: - Cooldown

    private var cooldownOverlay: some View {
        ZStack {
            Rectangle()
                .fill(Color.envoyVoid.opacity(0.45))

            CombatCooldownFrame()
                .trim(from: 0, to: progress)
                .stroke(
                    gold,
                    style: StrokeStyle(
                        lineWidth: 2.5,
                        lineCap: .square,
                        lineJoin: .miter
                    )
                )
                .padding(1.5)

            Text(
                remaining,
                format: .number.precision(
                    .fractionLength(1)
                )
            )
            .font(
                .system(
                    size: size * 0.28,
                    weight: .semibold,
                    design: .monospaced
                )
            )
            .monospacedDigit()
            .foregroundStyle(Color.envoyIvory)
        }
        .allowsHitTesting(false)
    }

    // MARK: - Unavailable

    private var unavailableOverlay: some View {
        ZStack {
            Rectangle()
                .fill(Color.envoyVoid.opacity(0.25))

            Text("NOT READY")
                .font(
                    .system(
                        size: 9,
                        weight: .semibold,
                        design: .monospaced
                    )
                )
                .foregroundStyle(Color.envoyWarning)
        }
        .allowsHitTesting(false)
    }

    // MARK: - Energy Indicator

    private var energyIndicator: some View {
        HStack(spacing: 4) {
            if isHeavyAttack {
                GameIcon(id: "energy")
                    .frame(width: 11, height: 11)

                Text(attack.energyCost.formatted())
            } else {
                Text("FREE")
            }
        }
        .font(
            .system(
                size: 10,
                weight: .semibold,
                design: .monospaced
            )
        )
        .monospacedDigit()
        .foregroundStyle(
            isHeavyAttack
                ? Color.envoyEnergy
                : Color.envoyGoldLight
        )
        .padding(.horizontal, 6)
        .frame(
            minWidth: size * 0.65,
            minHeight: 18
        )
        .background(Color.envoyVoid)
        .overlay {
            Rectangle()
                .strokeBorder(
                    accent.opacity(0.65),
                    lineWidth: 1
                )
        }
        .allowsHitTesting(false)
    }

    // MARK: - Attack Label

    private var attackLabel: some View {
        Text(attack.name.uppercased())
            .font(
                .system(
                    size: 9,
                    weight: .medium,
                    design: .serif
                )
            )
            .tracking(0.5)
            .foregroundStyle(accent)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.7)
            .frame(minHeight: 22)
    }

    // MARK: - Accessibility

    private var accessibilityStatus: String {
        if isCoolingDown {
            let seconds = remaining.formatted(
                .number.precision(.fractionLength(1))
            )

            return "Cooldown: \(seconds) seconds"
        }

        return isReady ? "Ready" : "Unavailable"
    }
}

// MARK: - Cooldown Frame

private struct CombatCooldownFrame: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()

        path.move(
            to: CGPoint(x: rect.midX, y: rect.minY)
        )

        path.addLine(
            to: CGPoint(x: rect.maxX, y: rect.minY)
        )

        path.addLine(
            to: CGPoint(x: rect.maxX, y: rect.maxY)
        )

        path.addLine(
            to: CGPoint(x: rect.minX, y: rect.maxY)
        )

        path.addLine(
            to: CGPoint(x: rect.minX, y: rect.minY)
        )

        path.closeSubpath()

        return path
    }
}
