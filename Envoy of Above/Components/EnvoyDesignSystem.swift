//
//  EnvoyDesignSystem.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 15.12.26.
//

import SwiftUI

// MARK: - Shared metrics

nonisolated enum EnvoyDesign {
    static let spacing: CGFloat = 12
    static let panelInset: CGFloat = 14
    static let menuSpacing: CGFloat = 24
    static let menuInset: CGFloat = 28
    static let menuWidth: CGFloat = 420
    static let stroke: CGFloat = 1
    static let cornerLength: CGFloat = 18
    static let target: CGFloat = 44
    static let buttonHeight: CGFloat = 48
    static let pressDuration = 0.12
    static let tabDuration = 0.18
    static let buttonFont = Font.system(
        size: 14,
        weight: .medium,
        design: .serif
    )
    static let controlFont = Font.system(
        size: 11,
        weight: .medium,
        design: .serif
    )
}

// MARK: - Studio surfaces

struct EnvoyStudioBackground: View {
    var body: some View {
        ZStack {
            Color.envoyBackground
            RadialGradient.envoyAmbient
            LinearGradient.envoyStudioShade
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    func envoyFrame(ornamented: Bool = false) -> some View {
        overlay {
            Rectangle()
                .strokeBorder(Color.envoyBorder, lineWidth: EnvoyDesign.stroke)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            if ornamented {
                EnvoyMenuCorners()
                    .stroke(Color.envoyGold, lineWidth: EnvoyDesign.stroke)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
    }

    func envoyPanel(ornamented: Bool = false, opacity: Double = 0.85)
        -> some View
    {
        background(Color.envoySurface.opacity(opacity))
            .envoyFrame(ornamented: ornamented)
    }

    func envoyControl(selected: Bool) -> some View {
        background(selected ? Color.envoyElevated : Color.envoySurface)
            .overlay {
                Rectangle()
                    .strokeBorder(
                        selected ? Color.envoyGold : Color.envoyBorder,
                        lineWidth: EnvoyDesign.stroke
                    )
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
    }
}

// MARK: - Studio navigation

struct EnvoyStudioTab: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    let title: String
    let selected: Bool
    let action: @MainActor () -> Void

    init(
        _ title: String,
        selected: Bool,
        action: @escaping @MainActor () -> Void
    ) {
        self.title = title
        self.selected = selected
        self.action = action
    }

    var body: some View {
        Button {
            withAnimation(
                reduceMotion
                    ? nil : .easeInOut(duration: EnvoyDesign.tabDuration)
            ) {
                action()
            }
        } label: {
            Text(title.uppercased())
                .font(EnvoyDesign.controlFont)
                .tracking(0.8)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
                .foregroundStyle(
                    selected ? Color.envoySelection : Color.envoyTextSecondary
                )
                .frame(maxWidth: .infinity, minHeight: EnvoyDesign.target)
                .envoyControl(selected: selected)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct EnvoyNavigationButton: View {
    @Environment(\.isEnabled) private var enabled
    let title: String
    let symbol: String
    let action: @MainActor () -> Void

    init(
        _ title: String,
        symbol: String,
        action: @escaping @MainActor () -> Void
    ) {
        self.title = title
        self.symbol = symbol
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol).accessibilityHidden(true)
                Text(title).tracking(3)
            }
            .font(EnvoyDesign.controlFont)
            .foregroundStyle(
                enabled ? Color.envoyGold : Color.envoyTextDisabled
            )
            .padding(.horizontal, 8)
            .frame(minHeight: EnvoyDesign.target)
            .contentShape(Rectangle())
        }
        .buttonStyle(EnvoyButtonStyle())
    }
}

struct EnvoyArrowButton: View {
    @Environment(\.isEnabled) private var enabled
    let symbol: String
    let label: String
    let action: @MainActor () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(
                    enabled ? Color.envoyGold : Color.envoyTextDisabled
                )
                .frame(width: EnvoyDesign.target, height: EnvoyDesign.target)
                .envoyControl(selected: false)
                .contentShape(Rectangle())
        }
        .buttonStyle(EnvoyButtonStyle())
        .accessibilityLabel(label)
    }
}

// MARK: - Segmented slider

struct EnvoyForgeSlider: View {

    @Binding var value: Double

    let range: ClosedRange<Double>
    let step: Double
    let title: String

    var segments = 24
    var showsPercentage = false

    @Environment(\.isEnabled) private var enabled

    private var normalized: Double {

        let span = range.upperBound - range.lowerBound

        guard span > 0 else { return 0 }

        return min(
            1,
            max(
                0,
                (value - range.lowerBound) / span
            )
        )
    }

    var body: some View {

        GeometryReader { geometry in

            HStack(spacing: 2) {

                ForEach(0..<segments, id: \.self) { index in

                    Rectangle()
                        .fill(
                            Double(index + 1)
                                / Double(segments)
                                <= normalized

                                ? (enabled
                                    ? Color.envoyGold : Color.envoyTextDisabled)
                                : Color.envoyBorder
                        )
                        .frame(height: 12)
                }
            }
            .frame(height: EnvoyDesign.target)
            .contentShape(Rectangle())
            .gesture(

                DragGesture(minimumDistance: 0)
                    .onChanged { gesture in

                        guard geometry.size.width > 0 else {
                            return
                        }

                        let position = min(
                            1,
                            max(
                                0,
                                Double(
                                    gesture.location.x
                                        / geometry.size.width
                                )
                            )
                        )

                        let span =
                            range.upperBound
                            - range.lowerBound

                        let raw =
                            range.lowerBound
                            + position * span

                        let rounded =
                            range.lowerBound
                            + ((raw - range.lowerBound)
                            / step).rounded() * step

                        value = min(
                            range.upperBound,
                            max(
                                range.lowerBound,
                                rounded
                            )
                        )
                    }
            )
        }
        .frame(height: EnvoyDesign.target)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(
            showsPercentage
                ? value.formatted(.percent.precision(.fractionLength(0)))
                : value.formatted(
                    .number.precision(.fractionLength(2))
                )
        )
        .accessibilityAdjustableAction { direction in

            switch direction {

            case .increment:

                value = min(
                    range.upperBound,
                    value + step
                )

            case .decrement:

                value = max(
                    range.lowerBound,
                    value - step
                )

            @unknown default:
                break
            }
        }
    }
}
