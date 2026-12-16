//
//  AttackDefinition.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import Foundation

nonisolated struct AttackDefinition:
    Codable, Identifiable, Sendable
{

    let id: String
    let name: String
    let iconID: String

    let damage: Double
    let energyCost: Double
    let cooldown: Double

    let range: Double
    let angle: Double
    let knockback: Double
}
