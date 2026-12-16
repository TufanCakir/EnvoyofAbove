//
//  CombatManager.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import Foundation
import Observation

@MainActor
@Observable
final class CombatManager {

    private(set) var energy: Double = 100

    let maxEnergy: Double = 100

    private(set) var attacks: [AttackDefinition] = []

    private(set) var cooldowns: [String: Double] = [:]

    private(set) var recoveryRemaining: Double = 0

    var energyRegeneration: Double = 8

    // MARK: - Loading

    func loadAttacks() throws {

        guard
            let url = Bundle.main.url(
                forResource: "attacks",
                withExtension: "json"
            )
        else {
            throw CocoaError(.fileNoSuchFile)
        }

        let data = try Data(contentsOf: url)

        let definitions = try JSONDecoder().decode(
            [AttackDefinition].self,
            from: data
        )

        guard
            Set(definitions.map(\.id)).count
                == definitions.count,

            definitions.allSatisfy({ attack in

                !attack.id.isEmpty
                    && [
                        attack.damage,
                        attack.energyCost,
                        attack.cooldown,
                        attack.range,
                        attack.angle,
                        attack.knockback,
                    ].allSatisfy {
                        $0.isFinite && $0 >= 0
                    } && attack.range > 0 && attack.angle > 0
                    && attack.angle <= 360
            })
        else {

            throw CocoaError(.fileReadCorruptFile)
        }

        attacks = definitions
        cooldowns.removeAll()
    }

    // MARK: - Attack

    func canAttack(_ id: String) -> Bool {

        guard
            let attack = attacks.first(
                where: { $0.id == id }
            )
        else {
            return false
        }

        return energy >= attack.energyCost && cooldownRemaining(for: id) <= 0
            && recoveryRemaining <= 0
    }

    func performAttack(
        _ id: String
    ) -> AttackDefinition? {

        guard canAttack(id),

            let attack = attacks.first(
                where: { $0.id == id }
            )
        else {
            return nil
        }

        energy -= attack.energyCost

        cooldowns[id] = attack.cooldown

        recoveryRemaining = min(
            attack.cooldown,
            0.25
        )

        return attack
    }

    // MARK: - Cooldown

    func cooldownRemaining(
        for id: String
    ) -> Double {

        cooldowns[id] ?? 0
    }

    func cooldownProgress(
        for attack: AttackDefinition
    ) -> Double {

        guard attack.cooldown > 0 else {
            return 0
        }

        return min(
            1,
            max(
                0,
                cooldownRemaining(for: attack.id)
                    / attack.cooldown
            )
        )
    }

    // MARK: - Game Loop

    func update(deltaTime: Double) {

        guard deltaTime.isFinite,
            deltaTime > 0
        else {
            return
        }

        if energy < maxEnergy {

            energy = min(
                maxEnergy,
                energy + energyRegeneration * deltaTime
            )
        }

        if recoveryRemaining > 0 {

            recoveryRemaining = max(
                0,
                recoveryRemaining - deltaTime
            )
        }

        for id in Array(cooldowns.keys) {

            let remaining = max(
                0,
                cooldownRemaining(for: id) - deltaTime
            )

            if remaining == 0 {
                cooldowns.removeValue(forKey: id)
            } else {
                cooldowns[id] = remaining
            }
        }
    }

    // MARK: - Energy

    func restoreEnergy(_ amount: Double) {

        guard amount.isFinite,
            amount > 0
        else {
            return
        }

        energy = min(maxEnergy, energy + amount)
    }

    func reset() {

        energy = maxEnergy
        cooldowns.removeAll()
        recoveryRemaining = 0
    }
}
