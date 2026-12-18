//
//  SpiritMind.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 18.12.26.
//

import Foundation

nonisolated struct SpiritMind {
    enum Intent: String, Codable {
        case neutral, territorial, defensive, aggressive, evasive
    }
    enum State: String, CaseIterable {
        case idle, patrol, investigate, alert, chase, attack, defend, dodge
        case retreat, recover, cast, summon, protect, stagger, sealed, pacified
    }
    struct Sense {
        let visible, threatened, casting, ally, second, hazard, opposed,
            depleted: Bool
        let distance, life, range: Double
    }

    var state = State.idle
    var remaining = 0.0
    var reaction = 0.0
    var provoked = false
    var summoned = false
    var noticed = false

    mutating func set(_ next: State, for time: Double = 0) {
        state = next
        remaining = time
    }

    mutating func update(
        _ input: Sense,
        spirit: SpiritTrials.Spirit?,
        elapsed: Double
    ) {
        guard state != .sealed, state != .pacified else { return }
        remaining = max(0, remaining - elapsed)
        reaction = max(0, reaction - elapsed)
        if remaining > 0 { return }
        let intent = spirit?.intent ?? .territorial
        if !provoked {
            if intent == .neutral {
                set(.idle)
                return
            }
            if intent == .defensive && input.distance > 1.65 {
                set(.patrol)
                return
            }
            if intent == .territorial && input.distance > 2.8 {
                set(.patrol)
                return
            }
        }
        if !input.visible {
            set(
                noticed || provoked || intent == .aggressive
                    ? .investigate : .patrol
            )
            return
        }
        if !noticed {
            noticed = true
            set(.alert, for: input.depleted ? 0.12 : 0.32)
            return
        }
        if spirit?.summons == true && input.second && !summoned && !input.ally {
            summoned = true
            set(.summon, for: 0.65)
            return
        }
        if reaction == 0 {
            if input.hazard
                || (input.casting
                    && (intent == .evasive || spirit?.kind == "鬼"))
            {
                reaction = 3.2
                set(.dodge, for: 0.28)
                return
            }
            if input.life < (spirit?.courage ?? 0.18) && input.distance < 1.6
                && !input.depleted
            {
                reaction = 4
                set(.retreat, for: 0.45)
                return
            }
            if input.threatened
                && (intent == .defensive || spirit?.kind == "神"
                    || input.opposed)
            {
                reaction = 3
                set(.defend, for: 0.55)
                return
            }
        }
        if input.ally && spirit == nil && input.distance > 1.8 {
            set(.protect)
            return
        }
        if input.distance <= input.range {
            set(input.second ? .cast : .attack)
        } else {
            set(.chase)
        }
    }
}
