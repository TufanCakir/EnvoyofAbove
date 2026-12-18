//
//  PlayerStatus.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import Foundation

nonisolated struct PlayerStatus: Codable, Sendable, Equatable {

    // MARK: - Progression

    var level: Int = 1
    var xp: Int = 0
    var maxXP: Int = 100

    // MARK: - Vitality

    var health: Int = 100
    var maxHealth: Int = 100

    var energy: Int = 100
    var maxEnergy: Int = 100

    // MARK: - Combat

    var damage: Int = 15
    var defense: Int = 5

    var criticalChance: Double = 5.0
    var criticalDamage: Double = 150.0

    // MARK: - Currency

    var sigil: Int = 0
    var coins: Int = 0

    // MARK: - Cards

    // Optional so saves from before the campaign remain readable.
    struct Journey: Codable, Equatable, Sendable {
        var completed = 0
        var food = 3
        var water = 3
        var inHell = false
    }

    var spirit: SpiritJourney?

    private var savedJourney: Journey?
    var journey: Journey {
        get { savedJourney ?? Journey() }
        set { savedJourney = newValue }
    }

    mutating func tendWound() {
        guard hellfireWounds > 0 else { return }
        if hunger > 0, journey.food > 0 {
            journey.food -= 1
            eat(100)
        } else if hunger == 0, journey.water > 0 {
            journey.water -= 1
            treatHellfireWounds(1)
        }
    }

    var availableCards: Int = 0
    var usedCards: Int = 0
    var blessedCards: Int = 0

    // MARK: - Condition

    var hellfireWounds: Int = 0
    var hunger: Int = 0
    var thirst: Int = 0

    // MARK: - Identity

    var color: String = "#C9A477"
    var title: String = "Envoy"

    // MARK: - Vitality Status

    var isAlive: Bool {
        health > 0
    }

    var isDead: Bool {
        !isAlive
    }

    var isCritical: Bool {
        isAlive && healthPercentage <= 0.25
    }

    var isExhausted: Bool {
        energy <= 0
    }

    var isHungry: Bool {
        hunger >= 75
    }

    var isThirsty: Bool {
        thirst >= 75
    }

    var hasHellfireWounds: Bool {
        hellfireWounds > 0
    }

    var canFight: Bool {
        isAlive
    }

    var canConsumeCard: Bool {
        isAlive && availableCards > 0
    }

    // MARK: - Percentages

    var healthPercentage: Double {
        normalized(health, maximum: maxHealth)
    }

    var energyPercentage: Double {
        normalized(energy, maximum: maxEnergy)
    }

    var xpPercentage: Double {
        normalized(xp, maximum: maxXP)
    }

    var hungerPercentage: Double {
        normalized(hunger, maximum: 100)
    }

    var thirstPercentage: Double {
        normalized(thirst, maximum: 100)
    }

    var criticalChanceMultiplier: Double {
        guard criticalChance.isFinite else { return 0 }

        return min(1, max(0, criticalChance / 100))
    }

    var criticalDamageMultiplier: Double {
        guard criticalDamage.isFinite else { return 1 }

        return max(1, criticalDamage / 100)
    }

    var remainingXP: Int {
        max(0, maxXP - xp)
    }

    // MARK: - Health

    @discardableResult
    mutating func receiveDamage(_ amount: Int) -> Int {

        guard isAlive, amount > 0 else {
            return 0
        }

        let reducedDamage = max(
            1,
            amount - max(0, defense)
        )

        let actualDamage = min(health, reducedDamage)

        health -= actualDamage

        return actualDamage
    }

    @discardableResult
    mutating func heal(_ amount: Int) -> Int {

        guard isAlive, amount > 0 else {
            return 0
        }

        let restored = min(
            amount,
            max(0, maxHealth - health)
        )

        health += restored

        return restored
    }

    mutating func revive() {

        health = max(1, maxHealth)
        energy = max(0, maxEnergy)
    }

    // MARK: - Energy

    func hasEnergy(_ amount: Int) -> Bool {

        amount >= 0 && energy >= amount
    }

    @discardableResult
    mutating func consumeEnergy(_ amount: Int) -> Bool {

        guard isAlive, hasEnergy(amount) else {
            return false
        }

        energy -= amount

        return true
    }

    mutating func restoreEnergy(_ amount: Int) {

        guard isAlive, amount > 0 else {
            return
        }

        energy += min(
            amount,
            max(0, maxEnergy - energy)
        )
    }

    // MARK: - Progression

    @discardableResult
    mutating func gainXP(_ amount: Int) -> Int {

        guard amount > 0 else {
            return 0
        }

        xp += amount

        maxXP = max(1, maxXP)

        var levelsGained = 0

        while xp >= maxXP {

            xp -= maxXP

            levelUp()

            levelsGained += 1
        }

        return levelsGained
    }

    private mutating func levelUp() {

        level += 1

        maxXP = max(
            maxXP + 1,
            Int(Double(maxXP) * 1.25)
        )

        maxHealth += 10
        maxEnergy += 5

        damage += 2
        defense += 1

        if isAlive {
            health = maxHealth
            energy = maxEnergy
        }
    }

    // MARK: - Currency

    mutating func addCoins(_ amount: Int) {

        guard amount > 0 else { return }

        coins += amount
    }

    mutating func addSigil(_ amount: Int) {

        guard amount > 0 else { return }

        sigil += amount
    }

    @discardableResult
    mutating func spendCoins(_ amount: Int) -> Bool {

        guard amount >= 0,
            coins >= amount
        else {
            return false
        }

        coins -= amount

        return true
    }

    @discardableResult
    mutating func spendSigil(_ amount: Int) -> Bool {

        guard amount >= 0,
            sigil >= amount
        else {
            return false
        }

        sigil -= amount

        return true
    }

    // MARK: - Cards

    @discardableResult
    mutating func consumeCard(
        hellfireCost: Int = 1
    ) -> Bool {

        guard canConsumeCard,
            hellfireCost >= 0
        else {
            return false
        }

        availableCards -= 1
        usedCards += 1

        hellfireWounds += hellfireCost

        return true
    }

    // MARK: - Condition

    mutating func increaseHunger(_ amount: Int) {

        guard amount > 0 else { return }

        hunger += min(amount, max(0, 100 - hunger))
    }

    mutating func increaseThirst(_ amount: Int) {

        guard amount > 0 else { return }

        thirst += min(amount, max(0, 100 - thirst))
    }

    mutating func eat(_ amount: Int) {

        guard isAlive, amount > 0 else { return }

        hunger -= min(hunger, amount)
    }

    mutating func drink(_ amount: Int) {

        guard isAlive, amount > 0 else { return }

        thirst -= min(thirst, amount)
    }

    mutating func treatHellfireWounds(_ amount: Int) {

        guard isAlive, amount > 0 else { return }

        hellfireWounds -= min(hellfireWounds, amount)
    }

    // MARK: - Validation

    mutating func normalize() {

        level = max(1, level)

        maxXP = max(1, maxXP)
        xp = max(0, xp)

        maxHealth = max(1, maxHealth)
        maxEnergy = max(1, maxEnergy)

        health = min(maxHealth, max(0, health))
        energy = min(maxEnergy, max(0, energy))

        damage = max(0, damage)
        defense = max(0, defense)

        criticalChance =
            criticalChance.isFinite
            ? min(100, max(0, criticalChance))
            : 0

        criticalDamage =
            criticalDamage.isFinite
            ? max(100, criticalDamage)
            : 100

        coins = max(0, coins)
        sigil = max(0, sigil)

        availableCards = max(0, availableCards)
        usedCards = max(0, usedCards)
        blessedCards = max(0, blessedCards)

        hellfireWounds = max(0, hellfireWounds)

        hunger = min(100, max(0, hunger))
        thirst = min(100, max(0, thirst))
    }

    // MARK: - Helpers

    private func normalized(
        _ value: Int,
        maximum: Int
    ) -> Double {

        guard maximum > 0 else {
            return 0
        }

        return min(
            1,
            max(
                0,
                Double(value) / Double(maximum)
            )
        )
    }
}
