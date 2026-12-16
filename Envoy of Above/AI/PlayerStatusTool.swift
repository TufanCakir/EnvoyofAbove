//
//  PlayerStatusTool.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import Foundation
import FoundationModels

@available(iOS 26.0, *)
struct PlayerStatusTool: Tool {

    let name = "getPlayerStatus"

    let description = """
        Retrieves live, authoritative player statistics.

        Use this tool whenever the player asks about their
        current status, health, energy, progression, combat,
        currency, cards, condition or identity.

        Select the most relevant category.
        Use 'all' for a complete player overview.

        Never invent or estimate player statistics.
        """

    // MARK: - Data Provider

    private let playerProvider: @MainActor @Sendable () -> PlayerStatus

    init(
        playerProvider:
            @escaping @MainActor @Sendable () -> PlayerStatus
    ) {
        self.playerProvider = playerProvider
    }

    // MARK: - Categories

    @Generable
    enum Category {

        case all
        case identity
        case progression
        case vitality
        case combat
        case currency
        case cards
        case condition
    }

    // MARK: - Arguments

    @Generable
    struct Arguments {

        @Guide(
            description: """
                The player statistics category required
                to answer the current question.
                """
        )
        var category: Category
    }

    // MARK: - Tool Execution

    func call(arguments: Arguments) async throws -> String {

        try Task.checkCancellation()

        let player = await playerProvider()

        print(
            "[EOA Intelligence] PlayerStatusTool:",
            arguments.category
        )

        let result =
            switch arguments.category {

            case .all:
                [
                    identity(player),
                    progression(player),
                    vitality(player),
                    combat(player),
                    currency(player),
                    cards(player),
                    condition(player),
                ]
                .joined(separator: "\n\n")

            case .identity:
                identity(player)

            case .progression:
                progression(player)

            case .vitality:
                vitality(player)

            case .combat:
                combat(player)

            case .currency:
                currency(player)

            case .cards:
                cards(player)

            case .condition:
                condition(player)
            }

        return """
            LIVE PLAYER STATUS

            \(result)

            SOURCE: Envoy Engine
            """
    }

    // MARK: - Identity

    private func identity(
        _ player: PlayerStatus
    ) -> String {

        """
        [IDENTITY]
        Title: \(player.title)
        Level: \(player.level)
        Color: \(player.color)
        Alive: \(player.isAlive)
        """
    }

    // MARK: - Progression

    private func progression(
        _ player: PlayerStatus
    ) -> String {

        """
        [PROGRESSION]
        Level: \(player.level)
        XP: \(player.xp)/\(player.maxXP)
        Progress: \(percentage(
            current: Double(player.xp),
            maximum: Double(player.maxXP)
        ))%
        """
    }

    // MARK: - Vitality

    private func vitality(
        _ player: PlayerStatus
    ) -> String {

        """
        [VITALITY]
        Health: \(player.health)/\(player.maxHealth)
        Health Percentage: \(percentage(
            current: Double(player.health),
            maximum: Double(player.maxHealth)
        ))%
        Energy: \(player.energy)/\(player.maxEnergy)
        Energy Percentage: \(percentage(
            current: Double(player.energy),
            maximum: Double(player.maxEnergy)
        ))%
        Alive: \(player.isAlive)
        """
    }

    // MARK: - Combat

    private func combat(
        _ player: PlayerStatus
    ) -> String {

        """
        [COMBAT]
        Damage: \(player.damage)
        Defense: \(player.defense)
        Critical Chance: \(player.criticalChance)%
        Critical Damage: \(player.criticalDamage)%
        Health: \(player.health)/\(player.maxHealth)
        Energy: \(player.energy)/\(player.maxEnergy)
        Hellfire Wounds: \(player.hellfireWounds)
        Alive: \(player.isAlive)
        """
    }

    // MARK: - Currency

    private func currency(
        _ player: PlayerStatus
    ) -> String {

        """
        [CURRENCY]
        Sigil: \(player.sigil)
        Coins: \(player.coins)
        """
    }

    // MARK: - Cards

    private func cards(
        _ player: PlayerStatus
    ) -> String {

        """
        [CARDS]
        Available Cards: \(player.availableCards)
        Used Cards: \(player.usedCards)
        Blessed Cards: \(player.blessedCards)
        Hellfire Wounds: \(player.hellfireWounds)
        """
    }

    // MARK: - Condition

    private func condition(
        _ player: PlayerStatus
    ) -> String {

        """
        [CONDITION]
        Hellfire Wounds: \(player.hellfireWounds)
        Hunger: \(player.hunger)/100
        Thirst: \(player.thirst)/100
        Alive: \(player.isAlive)
        """
    }

    // MARK: - Helpers

    private func percentage(
        current: Double,
        maximum: Double
    ) -> Int {

        guard current.isFinite,
            maximum.isFinite,
            maximum > 0
        else {
            return 0
        }

        let ratio = min(1, max(0, current / maximum))

        return Int((ratio * 100).rounded())
    }
}
