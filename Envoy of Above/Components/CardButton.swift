//
//  CardButton.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

struct CardButton: View {

    // MARK: - Configuration

    let availableCards: Int
    var size: CGFloat = 64

    let action: () -> Void

    @Environment(\.isEnabled)
    private var isEnabled

    private let gold = EnvoyMenuTheme.gold

    // MARK: - State

    private var count: Int {
        max(0, availableCards)
    }

    private var hasCards: Bool {
        count > 0
    }

    private var accent: Color {
        hasCards ? gold : Color.envoyMuted
    }

    // MARK: - Body

    var body: some View {
        Button(action: action) {
            ZStack {
                background
                frameDecoration
                cardIcon
            }
            .frame(width: size, height: size)
            .overlay(alignment: .bottom) {
                counter
                    .offset(y: 4)
            }
            .frame(minWidth: 44, minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(GameControlButtonStyle())
        .opacity(isEnabled ? 1 : 0.4)
        .accessibilityLabel("Infernal Cards")
        .accessibilityValue(
            "\(count.formatted()) available"
        )
        .accessibilityHint("Opens the pact reserve")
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
                                Color.infernalHellfire.opacity(
                                    hasCards ? 0.22 : 0
                                ),
                                Color.infernalAbyss.opacity(
                                    hasCards ? 0.12 : 0
                                ),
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
                    accent.opacity(0.55),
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
        .accessibilityHidden(true)
    }

    // MARK: - Card Icon

    private var cardIcon: some View {
        GameIcon(id: "card")
            .frame(
                width: size * 0.64,
                height: size * 0.64
            )
            .offset(y: -4)
            .saturation(hasCards ? 1 : 0)
            .opacity(hasCards ? 1 : 0.35)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    // MARK: - Counter

    private var counter: some View {
        Text(count.formatted())
            .font(
                .system(
                    size: 11,
                    weight: .semibold,
                    design: .monospaced
                )
            )
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.65)
            .foregroundStyle(
                hasCards
                    ? Color.envoyGoldLight
                    : Color.envoyTextDisabled
            )
            .padding(.horizontal, 6)
            .frame(
                minWidth: size * 0.70,
                minHeight: 20
            )
            .background {
                Rectangle()
                    .fill(Color.envoyVoid)
            }
            .overlay {
                Rectangle()
                    .strokeBorder(
                        accent.opacity(0.85),
                        lineWidth: 1
                    )
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: - Preview

#Preview {
    HStack(spacing: 24) {
        CardButton(availableCards: 12000) {}

        CardButton(availableCards: 845) {}

        CardButton(availableCards: 1) {}

        CardButton(availableCards: 0) {}
    }
    .padding(24)
    .background(Color.envoyVoid)
    .preferredColorScheme(.dark)
}
