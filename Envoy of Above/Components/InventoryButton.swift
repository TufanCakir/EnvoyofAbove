//
//  InventoryButton.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

struct InventoryButton: View {

    var itemCount: Int = 0

    let action: () -> Void

    private let gold = EnvoyMenuTheme.gold

    var body: some View {

        Button(action: action) {

            GameIcon(id: "inventory")
                .frame(width: 30, height: 30)
                .frame(width: 48, height: 48)
                .background(
                    .black.opacity(0.65),
                    in: Circle()
                )
                .overlay {
                    Circle()
                        .strokeBorder(
                            gold.opacity(0.35),
                            lineWidth: 1
                        )
                }
                .overlay(alignment: .bottomTrailing) {

                    if itemCount > 0 {

                        Text("\(itemCount)")
                            .font(
                                .system(
                                    size: 10,
                                    weight: .semibold,
                                    design: .monospaced
                                )
                            )
                            .foregroundStyle(.black)
                            .padding(5)
                            .background(gold, in: Circle())
                    }
                }
        }
        .buttonStyle(GameControlButtonStyle())
        .accessibilityLabel("Inventory")
        .accessibilityValue("\(itemCount) items")
    }
}

#Preview {
    InventoryButton(itemCount: 4) {
        print("Inventory opened")
    }
    .padding()
    .preferredColorScheme(.dark)
}
