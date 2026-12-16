//
//  EnvoyGameMenu.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

// MARK: - Menu Panel

struct EnvoyGameMenu<Content: View>: View {

    let title: String
    let subtitle: String
    let onClose: () -> Void

    @ViewBuilder var content: Content

    var body: some View {

        VStack(spacing: EnvoyDesign.menuSpacing) {

            header

            EnvoyMenuDivider()

            content

            EnvoyMenuDivider()

            Button(action: onClose) {

                Text("RETURN")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(EnvoyMenuButtonStyle())
        }
        .padding(EnvoyDesign.menuInset)
        .frame(maxWidth: EnvoyDesign.menuWidth)
        .envoyPanel(ornamented: true, opacity: 0.97)
    }

    private var header: some View {

        VStack(spacing: EnvoyDesign.spacing) {

            Rectangle()
                .strokeBorder(
                    EnvoyMenuTheme.gold,
                    lineWidth: EnvoyDesign.stroke
                )
                .frame(width: 14, height: 14)
                .rotationEffect(.degrees(45))
                .accessibilityHidden(true)

            Text(title.uppercased())
                .font(
                    .system(
                        size: 28,
                        weight: .medium,
                        design: .serif
                    )
                )
                .tracking(7)
                .multilineTextAlignment(.center)
                .foregroundStyle(EnvoyMenuTheme.gold)
                .accessibilityAddTraits(.isHeader)

            Text(subtitle.uppercased())
                .font(.caption2)
                .tracking(3)
                .foregroundStyle(EnvoyMenuTheme.secondary)
                .multilineTextAlignment(.center)
        }
    }
}

// MARK: - Corner Decoration

struct EnvoyMenuCorners: Shape {

    func path(in rect: CGRect) -> Path {

        let length = min(
            EnvoyDesign.cornerLength,
            rect.width / 2,
            rect.height / 2
        )
        var path = Path()
        for x in [rect.minX, rect.maxX] {
            for y in [rect.minY, rect.maxY] {
                path.move(
                    to: CGPoint(
                        x: x == rect.minX ? x + length : x - length,
                        y: y
                    )
                )
                path.addLine(to: CGPoint(x: x, y: y))
                path.addLine(
                    to: CGPoint(
                        x: x,
                        y: y == rect.minY ? y + length : y - length
                    )
                )
            }
        }
        return path
    }
}

// MARK: - Divider

struct EnvoyMenuDivider: View {

    var body: some View {

        HStack(spacing: 10) {

            line

            Rectangle()
                .fill(EnvoyMenuTheme.gold)
                .frame(width: 4, height: 4)
                .rotationEffect(.degrees(45))

            line
        }
        .accessibilityHidden(true)
    }

    private var line: some View {

        Rectangle()
            .fill(LinearGradient.envoyDivider)
            .frame(height: EnvoyDesign.stroke)
    }
}

// MARK: - Button Style

struct EnvoyMenuButtonStyle: ButtonStyle {

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    @Environment(\.isEnabled)
    private var isEnabled

    func makeBody(
        configuration: Configuration
    ) -> some View {

        HStack(spacing: EnvoyDesign.spacing) {

            Text("◇")
                .accessibilityHidden(true)

            configuration.label

            Text("◇")
                .accessibilityHidden(true)
        }
        .font(EnvoyDesign.buttonFont)
        .tracking(3)
        .foregroundStyle(
            isEnabled ? EnvoyMenuTheme.gold : EnvoyMenuTheme.disabled
        )
        .padding(.horizontal, EnvoyDesign.spacing)
        .frame(minHeight: EnvoyDesign.buttonHeight)
        .envoyControl(selected: configuration.isPressed)
        .contentShape(Rectangle())
        .scaleEffect(
            configuration.isPressed && !reduceMotion
                ? 0.98
                : 1
        )
        .animation(
            reduceMotion
                ? nil
                : .easeOut(duration: EnvoyDesign.pressDuration),
            value: configuration.isPressed
        )
    }
}
