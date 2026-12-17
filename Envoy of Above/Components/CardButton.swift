//
//  CardButton.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

struct CardButton: View {

    let availableCards: Int
    let action: () -> Void

    private let gold = EnvoyMenuTheme.gold

    var body: some View {

        Button(action: action) {

            ZStack(alignment: .bottomTrailing) {

                GameIcon(id: "card")
                    .frame(width: 38, height: 38)
                    .frame(width: 60, height: 60)
                    .background(
                        .black.opacity(0.65),
                        in: Circle()
                    )
                    .overlay {
                        Circle()
                            .strokeBorder(
                                gold.opacity(0.6)
                            )
                    }

                Text("\(availableCards)")
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.black)
                    .frame(minWidth: 22, minHeight: 22)
                    .padding(.horizontal, 4)
                    .background(gold, in: Capsule())
            }
        }
        .buttonStyle(GameControlButtonStyle())
        .accessibilityLabel("Infernal Cards")
        .accessibilityValue("\(availableCards) available")
    }
}

#Preview {
    CardButton(availableCards: 3) {}
        .padding()
        .preferredColorScheme(.dark)
}
