//
//  InventoryItem.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import Foundation

nonisolated enum InventoryCategory:
    String,
    Codable,
    CaseIterable,
    Identifiable,
    Sendable
{

    case all = "All"
    case consumables = "Consumables"
    case cards = "Cards"
    case equipment = "Equipment"
    case materials = "Materials"
    case quest = "Quest"

    var id: String {
        rawValue
    }
}

nonisolated struct InventoryItem:
    Codable,
    Identifiable,
    Hashable,
    Sendable
{

    let id: String
    let name: String
    let description: String
    let iconID: String
    let category: InventoryCategory

    var quantity: Int
}
