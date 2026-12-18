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

    var health: CGFloat = 100
    var coins = 0
    var sigils = 0
    var floorNumber = 1
    var interaction: String?
    var objective = ""
    var direction = ""

    private(set) var energy: Double = 100

    private(set) var maxEnergy: Double = 100
    private(set) var maxHealth: CGFloat = 100
    private(set) var damageBonus = 0.0
    @ObservationIgnored private var invulnerability = 0.0

    private var fighter: Fighter?
    private var pact: PactRules?
    private var effects: [CardEffectType: (value: Double, remaining: Double)] =
        [:]
    private(set) var summonCooldown = 0.0
    private(set) var sealCooldowns: [String: Double] = [:]

    var manifestSeconds = 0
    private(set) var dodgeReady = true
    private var evadeRemaining = 0.0
    private(set) var hitCount = 0

    func confirmHit() { hitCount &+= 1 }

    func evade(cost: Double, duration: Double, cooldown: Double) -> Bool {
        guard health > 0, dodgeReady, energy >= cost else { return false }
        energy -= cost
        invulnerability = max(invulnerability, duration)
        evadeRemaining = cooldown
        dodgeReady = false
        return true
    }
    var canBeHit: Bool { health > 0 && invulnerability <= 0 }

    func beginCooldown(_ seal: SpiritRules.Seal, extra: Double = 0) {
        sealCooldowns[seal.id] = Double(seal.cooldown) + extra
    }
    private(set) var wounds = 0
    private(set) var burnSeconds = 0
    private(set) var blessing = false
    @ObservationIgnored private var burnTimer = 0.0
    private var blessingTime = 0.0

    var frozen: Bool { effects[.freeze] != nil }
    var lifeSteal: Double { effects[.drain]?.value ?? 0 }
    var damageFactor: Double {
        (fighter?.damage ?? 1) * (effects[.damageMultiplier]?.value ?? 1)
    }

    var speedFactor: Double {
        (fighter?.speed ?? 1) * (effects[.movementSpeedMultiplier]?.value ?? 1)
    }

    func configure(_ fighter: Fighter, pact: PactRules) {
        self.fighter = fighter
        self.pact = pact
    }

    func setWounds(_ count: Int) {
        if wounds == 0 && count > 0 { burnTimer = pact?.graceSeconds ?? 0 }
        wounds = count
        burnSeconds = count == 0 ? 0 : Int(ceil(burnTimer))
    }

    func summon() {
        guard let skill = fighter?.summon, summonCooldown == 0, health > 0
        else { return }
        activate(
            CardEffect(
                type: skill.type,
                value: skill.value,
                duration: skill.duration
            ),
            blessed: false
        )
        summonCooldown = skill.cooldown
    }

    func activate(_ effect: CardEffect, blessed: Bool) {
        let factor = blessed ? (pact?.blessingMultiplier ?? 1) : 1
        let strength = effect.value * factor
        blessing = blessed
        blessingTime = blessed ? 4 : 0
        switch effect.type {
        case .freeze: effects[.freeze] = (1, effect.duration * factor)
        case .nova: break  // Applied to visible targets by the scene.
        case .heal: health = min(maxHealth, health + strength)
        case .restoreEnergy: restoreEnergy(strength)
        case .invulnerability:
            invulnerability = max(invulnerability, effect.duration * factor)
        default: effects[effect.type] = (strength, effect.duration)
        }
    }

    func applyProgress(_ status: PlayerStatus) {
        let baseline = PlayerStatus()
        damageBonus = Double(max(0, status.damage - baseline.damage))
        let newHealth = CGFloat(status.maxHealth)
        health = min(newHealth, health + max(0, newHealth - maxHealth))
        maxHealth = newHealth
        let newEnergy = Double(status.maxEnergy)
        energy = min(newEnergy, energy + max(0, newEnergy - maxEnergy))
        maxEnergy = newEnergy
    }

    func takeDamage(_ amount: Double) -> Bool {
        guard health > 0, invulnerability <= 0, amount > 0 else { return false }
        health = max(
            0,
            health - amount / max(1, effects[.defenseMultiplier]?.value ?? 1)
        )
        invulnerability = 1.5
        return true
    }

    private(set) var attacks: [AttackDefinition] = []

    private(set) var cooldowns: [String: Double] = [:]

    private(set) var recoveryRemaining: Double = 0

    var energyRegeneration: Double = 8

    // MARK: - Loading

    func loadAttacks() throws {

        let definitions = try GameJSON.attacks.decode([AttackDefinition].self)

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

        return health > 0 && energy >= attack.energyCost
            && cooldownRemaining(for: id) <= 0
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

        if !dodgeReady {
            evadeRemaining -= deltaTime
            if evadeRemaining <= 0 { dodgeReady = true }
        }
        if !sealCooldowns.isEmpty {
            sealCooldowns = sealCooldowns.compactMapValues {
                $0 > deltaTime ? $0 - deltaTime : nil
            }
        }
        if summonCooldown > 0 {
            summonCooldown = max(0, summonCooldown - deltaTime)
        }
        if blessingTime > 0 {
            blessingTime -= deltaTime
            if blessingTime <= 0 { blessing = false }
        }
        for (type, effect) in effects {
            let time = effect.remaining - deltaTime
            effects[type] = time > 0 ? (effect.value, time) : nil
        }
        // Hellfire is a pact cost. Armor and the hit cooldown cannot absorb it.
        if wounds > 0, let pact, health > 0 {
            burnTimer -= deltaTime
            if burnTimer <= 0 {
                health = max(0, health - pact.damagePerWound * Double(wounds))
                burnTimer = pact.tickSeconds
            }
            let seconds = Int(ceil(burnTimer))
            if seconds != burnSeconds { burnSeconds = seconds }
        }
        invulnerability = max(0, invulnerability - deltaTime)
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

        health = maxHealth
        if wounds > 0 {
            burnTimer = pact?.graceSeconds ?? 0
            burnSeconds = Int(ceil(burnTimer))
        }
        invulnerability = 0
        effects.removeAll()
        summonCooldown = 0
        sealCooldowns.removeAll()
        manifestSeconds = 0
        dodgeReady = true
        evadeRemaining = 0
        blessing = false
        blessingTime = 0
        interaction = nil
        objective = ""
        direction = ""
        energy = maxEnergy
        cooldowns.removeAll()
        recoveryRemaining = 0
    }
}
