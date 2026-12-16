//
//  EnergyBarView.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

struct EnergyBarView: View {

    let energy: Double
    let maxEnergy: Double

    private let gold = EnvoyMenuTheme.gold

    private var progress: Double {

        guard energy.isFinite,
            maxEnergy.isFinite,
            maxEnergy > 0
        else {
            return 0
        }

        return min(1, max(0, energy / maxEnergy))
    }

    var body: some View {

        HStack(spacing: 10) {

            GameIcon(id: "energy")
                .frame(width: 38, height: 38)

            VStack(alignment: .leading, spacing: 5) {

                HStack {

                    Text("ENERGY")
                        .tracking(2)

                    Spacer()

                    Text(
                        "\(energy, specifier: "%.0f") / \(maxEnergy, specifier: "%.0f")"
                    )
                    .monospacedDigit()
                }
                .font(
                    .system(
                        size: 10,
                        design: .monospaced
                    )
                )
                .foregroundStyle(gold)

                GeometryReader { geometry in

                    ZStack(alignment: .leading) {

                        Rectangle()
                            .fill(.black.opacity(0.7))

                        Rectangle()
                            .fill(
                                LinearGradient(
                                    colors: [
                                        gold.opacity(0.6),
                                        gold,
                                    ],
                                    startPoint: .bottom,
                                    endPoint: .top
                                )
                            )
                            .frame(
                                width: geometry.size.width.isFinite
                                    ? max(
                                        0,
                                        geometry.size.width
                                            * CGFloat(progress)
                                    )
                                    : 0
                            )
                    }
                    .overlay {
                        Rectangle()
                            .strokeBorder(gold.opacity(0.6))
                    }
                }
                .frame(height: 8)
            }
        }
        .accessibilityLabel("Energy")
        .accessibilityValue(
            "\(progress * 100, specifier: "%.0f") percent"
        )
    }
}
