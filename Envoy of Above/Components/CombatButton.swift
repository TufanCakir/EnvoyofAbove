//
//  CombatButton.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

struct CombatButton: View {

    let attack: AttackDefinition
    let combat: CombatManager
    let action: () -> Void

    var size: CGFloat = 76

    private let gold = EnvoyMenuTheme.gold

    var body: some View {

        Button(action: action) {

            VStack(spacing: 6) {

                ZStack {

                    Circle()
                        .fill(.black.opacity(0.7))

                    GameIcon(id: attack.iconID)
                        .frame(
                            width: size * 0.56,
                            height: size * 0.56
                        )
                        .opacity(
                            combat.canAttack(attack.id)
                                ? 1 : 0.35
                        )

                    Circle()
                        .strokeBorder(
                            gold.opacity(0.4),
                            lineWidth: 1
                        )

                    Circle()
                        .trim(
                            from: 0,
                            to: CGFloat(
                                combat.cooldownProgress(
                                    for: attack
                                )
                            )
                        )
                        .stroke(
                            gold,
                            style: StrokeStyle(
                                lineWidth: 3,
                                lineCap: .round
                            )
                        )
                        .rotationEffect(.degrees(-90))

                    if combat.cooldownRemaining(
                        for: attack.id
                    ) > 0 {

                        Text(
                            combat.cooldownRemaining(
                                for: attack.id
                            ),
                            format: .number
                                .precision(.fractionLength(1))
                        )
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(.white)
                    }
                }
                .frame(width: size, height: size)

                Text(attack.name.uppercased())
                    .font(
                        .system(
                            size: 8,
                            design: .monospaced
                        )
                    )
                    .foregroundStyle(gold)

                if attack.energyCost > 0 {

                    HStack(spacing: 3) {

                        GameIcon(id: "energy")
                            .frame(width: 10, height: 10)

                        Text(attack.energyCost.formatted())
                            .font(.caption2.monospacedDigit())
                    }
                    .foregroundStyle(gold)
                }
            }
        }
        .buttonStyle(GameControlButtonStyle())
        .disabled(!combat.canAttack(attack.id))
        .accessibilityLabel(attack.name)
    }
}
