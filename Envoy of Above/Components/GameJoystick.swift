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

    // MARK: - Configuration

    var size: CGFloat = 120
    var knobSize: CGFloat = 44
    var deadZone: CGFloat = 0.12
    var hapticsEnabled = true

    let onMovement: (CGVector) -> Void

    // MARK: - State

    @State private var offset: CGSize = .zero
    @GestureState private var isDragging = false

    // MARK: - Geometry

    private var baseSize: CGFloat {
        size.isFinite ? max(2, size) : 120
    }

    private var safeKnobSize: CGFloat {
        knobSize.isFinite
            ? min(max(1, knobSize), baseSize - 1)
            : min(44, baseSize - 1)
    }

    private var radius: CGFloat {
        max(1, (baseSize - safeKnobSize) / 2)
    }

    private var safeDeadZone: CGFloat {
        deadZone.isFinite
            ? min(0.95, max(0, deadZone))
            : 0.12
    }

    // MARK: - Body

    var body: some View {
        ZStack {
            joystickBase
            joystickKnob
        }
        .frame(width: baseSize, height: baseSize)
        .contentShape(Circle())
        .gesture(movementGesture)
        .sensoryFeedback(
            .impact(weight: .light),
            trigger: isDragging
        ) { oldValue, newValue in
            hapticsEnabled && !oldValue && newValue
        }
        .onChange(of: isDragging) { _, active in
            if !active {
                resetMovement()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase != .active {
                resetMovement()
            }
        }
        .onDisappear {
            resetMovement()
        }
        .accessibilityLabel("Movement joystick")
        .accessibilityHint("Drag to move the character")
    }

    // MARK: - Base

    private var joystickBase: some View {
        GameIcon(id: "joystick-base")
            .frame(width: baseSize, height: baseSize)
            .opacity(isDragging ? 1 : 0.65)
            .animation(
                reduceMotion ? nil : .easeOut(duration: 0.15),
                value: isDragging
            )
            .allowsHitTesting(false)
    }

    // MARK: - Knob

    private var joystickKnob: some View {
        GameIcon(id: "joystick-knob")
            .frame(
                width: safeKnobSize,
                height: safeKnobSize
            )
            .scaleEffect(
                isDragging && !reduceMotion ? 1.08 : 1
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
        guard scenePhase == .active else {
            resetMovement()
            return
        }

        let center = baseSize / 2

        let x = location.x - center
        let y = location.y - center

        let distance = hypot(x, y)

        guard distance.isFinite else {
            resetMovement()
            return
        }

        guard distance > 0 else {
            offset = .zero
            onMovement(.zero)
            return
        }

        let clampedDistance = min(distance, radius)

        let directionX = x / distance
        let directionY = y / distance

        offset = CGSize(
            width: directionX * clampedDistance,
            height: directionY * clampedDistance
        )

        let strength = clampedDistance / radius

        // Ignore small movements near the center.
        guard strength > safeDeadZone else {
            onMovement(.zero)
            return
        }

        // Remap the remaining range to 0...1.
        let adjustedStrength =
            (strength - safeDeadZone) / (1 - safeDeadZone)

        onMovement(
            CGVector(
                dx: directionX * adjustedStrength,
                dy: -directionY * adjustedStrength
            )
        )
    }

    // MARK: - Reset

    private func resetMovement() {
        onMovement(.zero)

        withAnimation(
            reduceMotion
                ? nil
                : .spring(
                    response: 0.25,
                    dampingFraction: 0.72
                )
        ) {
            offset = .zero
        }
    }
}

// MARK: - Preview

#Preview {
    GameJoystick { vector in
        print(vector)
    }
    .padding(40)
    .background(.black)
    .preferredColorScheme(.dark)
}
