//
//  InventoryButton.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

struct InventoryButton: View {

    // MARK: - Configuration

    var itemCount: Int = 0
    var size: CGFloat = 56

    let action: () -> Void

    @Environment(\.isEnabled)
    private var isEnabled

    private let gold = EnvoyMenuTheme.gold

    private var count: Int {
        max(0, itemCount)
    }

    private var countText: String {
        count > 99 ? "99+" : count.formatted()
    }

    // MARK: - Body

    var body: some View {
        Button(action: action) {
            ZStack {
                background
                frameDecoration
                inventoryIcon
            }
            .frame(width: size, height: size)
            .overlay(alignment: .bottomTrailing) {
                if count > 0 {
                    counter
                }
            }
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(GameControlButtonStyle())
        .opacity(isEnabled ? 1 : 0.4)
        .accessibilityLabel("Inventory")
        .accessibilityValue(
            "\(count) items"
        )
        .accessibilityHint("Opens the inventory")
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
                                gold.opacity(0.10),
                                .clear,
                            ],
                            center: .center,
                            startRadius: 0,
                            endRadius: size * 0.65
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
                    gold.opacity(0.25),
                    lineWidth: 0.5
                )
                .padding(4)

            EnvoyMenuCorners()
                .stroke(
                    gold.opacity(0.85),
                    lineWidth: 1.5
                )
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Icon

    private var inventoryIcon: some View {
        GameIcon(id: "inventory")
            .frame(
                width: size * 0.60,
                height: size * 0.60
            )
            .accessibilityHidden(true)
            .allowsHitTesting(false)
    }

    // MARK: - Counter

    private var counter: some View {
        Text(countText)
            .font(
                .system(
                    size: 10,
                    weight: .semibold,
                    design: .monospaced
                )
            )
            .monospacedDigit()
            .foregroundStyle(Color.envoyGoldLight)
            .padding(.horizontal, 5)
            .frame(minWidth: 20, minHeight: 18)
            .background {
                Rectangle()
                    .fill(Color.envoyVoid)
            }
            .overlay {
                Rectangle()
                    .strokeBorder(
                        gold,
                        lineWidth: 1
                    )
            }
            .offset(x: 3, y: 3)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: - Preview

#Preview {
    HStack(spacing: 24) {
        InventoryButton(itemCount: 0) {}

        InventoryButton(itemCount: 4) {}

        InventoryButton(itemCount: 24) {}

        InventoryButton(itemCount: 128) {}
    }
    .padding(24)
    .background(Color.envoyVoid)
    .preferredColorScheme(.dark)
}
