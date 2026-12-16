//
//  HealthBarView.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

struct HealthBarView: View {

    let health: CGFloat
    let maxHealth: CGFloat

    private let gold = EnvoyMenuTheme.gold

    private var progress: CGFloat {
        guard health.isFinite,
            maxHealth.isFinite,
            maxHealth > 0
        else {
            return 0
        }

        return min(max(health / maxHealth, 0), 1)
    }

    private var healthColor: Color {
        switch progress {
        case 0...0.25:
            .red
        case 0.25...0.5:
            .orange
        default:
            Color(red: 0.70, green: 0.13, blue: 0.22)
        }
    }

    var body: some View {
        HStack(spacing: 10) {

            GameIcon(id: "health")
                .frame(width: 38, height: 38)

            VStack(alignment: .leading, spacing: 5) {

                HStack {

                    Text("VITALITY")
                        .tracking(2)
                        .foregroundStyle(gold)

                    Spacer()

                    Text(
                        "\(health, specifier: "%.0f") / \(maxHealth, specifier: "%.0f")"
                    )
                    .monospacedDigit()
                    .foregroundStyle(.white)
                }
                .font(.system(size: 10, design: .monospaced))

                GeometryReader { geometry in

                    ZStack(alignment: .leading) {

                        Rectangle()
                            .fill(.black.opacity(0.7))

                        Rectangle()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        healthColor.opacity(0.6),
                                        healthColor,
                                    ],
                                    startPoint: .bottom,
                                    endPoint: .top
                                )
                            )
                            .frame(
                                width: max(
                                    0,
                                    geometry.size.width * progress
                                )
                            )
                    }
                    .overlay {
                        Rectangle()
                            .strokeBorder(
                                gold.opacity(0.6),
                                lineWidth: 1
                            )
                    }
                }
                .frame(height: 10)
            }
        }
        .animation(
            .easeOut(duration: 0.25),
            value: progress
        )
        .accessibilityLabel("Health")
        .accessibilityValue(
            "\(progress * 100, specifier: "%.0f") percent"
        )
    }
}

#Preview {
    HealthBarView(
        health: 75,
        maxHealth: 100
    )
    .frame(width: 240)
    .padding()
    .preferredColorScheme(.dark)
}
