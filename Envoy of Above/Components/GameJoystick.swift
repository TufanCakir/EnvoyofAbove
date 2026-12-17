//
//  GameJoystick.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

struct GameJoystick: View {

    // MARK: - Environment

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    @Environment(\.scenePhase)
    private var scenePhase

    @Environment(\.isEnabled)
    private var isEnabled

    // MARK: - Configuration

    var size: CGFloat = 120
    var knobSize: CGFloat = 44
    var deadZone: CGFloat = 0.12
    var hapticsEnabled = true

    let onMovement: (CGVector) -> Void

    private let gold = EnvoyMenuTheme.gold

    // MARK: - State

    @State private var offset: CGSize = .zero
    @State private var movement: CGVector = .zero
    @State private var strength: CGFloat = 0

    @GestureState private var isDragging = false

    // MARK: - Geometry

    private var baseSize: CGFloat {
        size.isFinite ? max(44, size) : 120
    }

    private var safeKnobSize: CGFloat {
        knobSize.isFinite
            ? min(max(12, knobSize), baseSize - 8)
            : min(44, baseSize - 8)
    }

    private var radius: CGFloat {
        max(1, (baseSize - safeKnobSize) / 2)
    }

    private var safeDeadZone: CGFloat {
        deadZone.isFinite
            ? min(0.95, max(0, deadZone))
            : 0.12
    }

    private var canMove: Bool {
        isEnabled && scenePhase == .active
    }

    private var directionAngle: Double {
        Double(
            atan2(offset.width, -offset.height)
        ) * 180 / .pi
    }

    // MARK: - Body

    var body: some View {
        ZStack {
            baseBackground
            joystickBase
            directionMarkers
            movementIndicator
            joystickKnob
        }
        .frame(width: baseSize, height: baseSize)
        .contentShape(Circle())
        .gesture(movementGesture)
        .allowsHitTesting(canMove)
        .opacity(isEnabled ? 1 : 0.4)
        .sensoryFeedback(
            .impact(weight: .light),
            trigger: isDragging
        ) { oldValue, newValue in
            hapticsEnabled
                && canMove
                && !oldValue
                && newValue
        }
        .onChange(of: isDragging) { _, active in
            if !active {
                resetMovement()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                resetMovement(animated: false)
            }
        }
        .onChange(of: isEnabled) { _, enabled in
            if !enabled {
                resetMovement(animated: false)
            }
        }
        .onDisappear {
            resetMovement(animated: false)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Movement joystick")
        .accessibilityHint("Drag to move the character")
    }

    // MARK: - Background

    private var baseBackground: some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [
                        Color.envoyElevated.opacity(0.85),
                        Color.envoySurface.opacity(0.9),
                        Color.envoyVoid.opacity(0.95),
                    ],
                    center: .center,
                    startRadius: 0,
                    endRadius: baseSize / 2
                )
            )
            .overlay {
                Circle()
                    .strokeBorder(
                        Color.envoyBorder,
                        lineWidth: 1
                    )
            }
            .allowsHitTesting(false)
    }

    // MARK: - Base

    private var joystickBase: some View {
        GameIcon(id: "joystick-base")
            .frame(
                width: baseSize,
                height: baseSize
            )
            .opacity(isDragging ? 1 : 0.75)
            .allowsHitTesting(false)
    }

    // MARK: - Direction Markers

    private var directionMarkers: some View {
        ZStack {
            Circle()
                .strokeBorder(
                    gold.opacity(0.25),
                    lineWidth: 1
                )
                .padding(baseSize * 0.08)

            Circle()
                .strokeBorder(
                    gold.opacity(0.15),
                    style: StrokeStyle(
                        lineWidth: 1,
                        dash: [2, 5]
                    )
                )
                .padding(baseSize * 0.17)

            ForEach(0..<4) { index in
                VStack {
                    Rectangle()
                        .fill(gold)
                        .frame(width: 5, height: 5)
                        .rotationEffect(.degrees(45))

                    Spacer(minLength: 0)
                }
                .padding(3)
                .rotationEffect(
                    .degrees(Double(index) * 90)
                )
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Movement Indicator

    private var movementIndicator: some View {
        ZStack {
            Circle()
                .trim(from: 0, to: 0.16)
                .stroke(
                    Color.flameOrange.opacity(
                        Double(strength) * 0.85
                    ),
                    style: StrokeStyle(
                        lineWidth: 3,
                        lineCap: .round
                    )
                )
                .rotationEffect(
                    .degrees(directionAngle - 118.8)
                )
                .padding(4)

            Path { path in
                let center = baseSize / 2

                path.move(
                    to: CGPoint(
                        x: center,
                        y: center
                    )
                )

                path.addLine(
                    to: CGPoint(
                        x: center + offset.width,
                        y: center + offset.height
                    )
                )
            }
            .stroke(
                gold.opacity(Double(strength) * 0.6),
                style: StrokeStyle(
                    lineWidth: 2,
                    lineCap: .round
                )
            )
        }
        .opacity(isDragging ? 1 : 0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Knob

    private var joystickKnob: some View {
        ZStack {
            Circle()
                .fill(Color.envoyVoid)

            Circle()
                .strokeBorder(
                    gold.opacity(0.65),
                    lineWidth: 1.5
                )

            GameIcon(id: "joystick-knob")
                .padding(2)
        }
        .frame(
            width: safeKnobSize,
            height: safeKnobSize
        )
        .offset(offset)
        .allowsHitTesting(false)
    }

    // MARK: - Gesture

    private var movementGesture: some Gesture {
        DragGesture(
            minimumDistance: 0,
            coordinateSpace: .local
        )
        .updating($isDragging) { _, state, _ in
            state = true
        }
        .onChanged { value in
            updateMovement(at: value.location)
        }
        .onEnded { _ in
            resetMovement()
        }
    }

    // MARK: - Movement

    private func updateMovement(at location: CGPoint) {
        guard canMove else {
            resetMovement(animated: false)
            return
        }

        let center = baseSize / 2

        let x = location.x - center
        let y = location.y - center

        let distance = hypot(x, y)

        guard distance.isFinite else {
            resetMovement(animated: false)
            return
        }

        guard distance > 0 else {
            offset = .zero
            strength = 0
            publishMovement(.zero)
            return
        }

        let directionX = x / distance
        let directionY = y / distance

        let clampedDistance = min(distance, radius)

        offset = CGSize(
            width: directionX * clampedDistance,
            height: directionY * clampedDistance
        )

        let rawStrength = clampedDistance / radius

        guard rawStrength > safeDeadZone else {
            strength = 0
            publishMovement(.zero)
            return
        }

        let adjustedStrength = min(
            1,
            max(
                0,
                (rawStrength - safeDeadZone)
                    / (1 - safeDeadZone)
            )
        )

        strength = adjustedStrength

        publishMovement(
            CGVector(
                dx: directionX * adjustedStrength,
                dy: -directionY * adjustedStrength
            )
        )
    }

    // MARK: - Movement Output

    private func publishMovement(_ vector: CGVector) {
        guard movement != vector else { return }

        movement = vector
        onMovement(vector)
    }

    // MARK: - Reset

    private func resetMovement(animated: Bool = true) {
        publishMovement(.zero)

        withAnimation(
            animated && !reduceMotion
                ? .spring(
                    response: 0.22,
                    dampingFraction: 0.82
                )
                : nil
        ) {
            offset = .zero
            strength = 0
        }
    }
}

// MARK: - Preview

#Preview {
    VStack(spacing: 32) {
        GameJoystick { vector in
            print(vector)
        }

        GameJoystick(
            size: 150,
            knobSize: 54
        ) { _ in }

        GameJoystick { _ in }
            .disabled(true)
    }
    .padding(32)
    .background(Color.envoyVoid)
    .preferredColorScheme(.dark)
}
