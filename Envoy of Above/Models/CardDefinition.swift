//
//  CardDefinition.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import Foundation

nonisolated enum CardRarity:
    String, Codable, CaseIterable, Sendable
{
    case common
    case uncommon
    case rare
    case epic
    case legendary
    case divine
}

nonisolated enum CardEffectType:
    String, Codable, Sendable
{

    case damageMultiplier
    case defenseMultiplier
    case heal
    case restoreEnergy
    case movementSpeedMultiplier
    case invulnerability, drain, freeze, nova
}

nonisolated struct CardEffect: Codable, Sendable {

    let type: CardEffectType
    let value: Double
    let duration: Double

    var displayName: String {

        switch type {

        case .damageMultiplier:
            "Damage ×\(value.formatted())"

        case .defenseMultiplier:
            "Defense ×\(value.formatted())"

        case .drain: "Lebensraub \(value.formatted(.percent))"
        case .freeze: "Zeitstillstand"
        case .nova: "Flächenschaden \(value.formatted())"
        case .heal:
            "Restore \(value.formatted()) HP"

        case .restoreEnergy:
            "Restore \(value.formatted()) Energy"

        case .movementSpeedMultiplier:
            "Movement ×\(value.formatted())"

        case .invulnerability:
            "Invulnerability"
        }
    }
}

nonisolated struct CardCost: Codable, Sendable {

    let hellfireWounds: Int
}

nonisolated struct CardDefinition:
    Codable, Identifiable, Sendable
{

    let version: Int
    let id: String
    let name: String
    var phase: String?
    let iconID: String
    let rarity: CardRarity
    let description: String

    let effect: CardEffect
    let cost: CardCost

    let blessable: Bool
    let consumable: Bool
}
