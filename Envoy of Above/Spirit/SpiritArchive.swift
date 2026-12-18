//
//  SpiritArchive.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 18.12.26.
//

import Foundation

nonisolated struct SpiritArchive {
    struct Faction: Codable, Identifiable {
        let id, name, vow: String
    }
    struct Person: Codable, Identifiable {
        let id, name, kin, goal: String
    }
    struct Secret: Codable, Identifiable {
        let id, name, body: String
    }
    struct Boss: Codable, Identifiable {
        let id: String
        let threshold, bonus: Int
        let mark, tint, title: String
        let moves: [CourtAttack]
    }
    struct Value: Codable, Identifiable {
        let id: String
        let name: String?
        let value: Int
    }

    let factions: [Faction]
    let people: [Person]
    let secrets: [Secret]
    let bosses: [Boss]
    let background: [SpiritTrials.Ending]
    let translations: [SpiritTrials.Ending]
    let combos: [Value]
    let status, blessings, rewards: [String: Int]

    private static func values(_ file: String, keys: Set<String>) throws
        -> [String: Int]
    {
        let rows: [Value] = try SixRealms.read(file)
        guard Set(rows.map(\.id)) == keys,
            rows.allSatisfy({ (1...100).contains($0.value) })
        else { throw CocoaError(.fileReadCorruptFile) }
        return Dictionary(uniqueKeysWithValues: rows.map { ($0.id, $0.value) })
    }

    init(_ laws: SpiritLaws, courts: [SpiritTrials.Court]) throws {
        factions = try SixRealms.read("factions")
        people = try SixRealms.read("deity_personalities")
        secrets = try SixRealms.read("lore")
        bosses = try SixRealms.read("bosses")
        background = try SixRealms.read("mythology")
        translations = try SixRealms.read("localization")
        combos = try SixRealms.read("talisman_combinations")
        status = try Self.values(
            "status_effects",
            keys: [
                "heal", "summon", "companion", "focus", "resistance",
                "hitstopMS", "pushPercent", "dodgeCost", "dodgeSpeed",
                "dodgeFrames", "dodgeCooldown",
            ]
        )
        blessings = try Self.values(
            "blessings",
            keys: ["upgrade", "power", "relic", "favor"]
        )
        rewards = try Self.values(
            "rewards",
            keys: ["trial", "study", "combo", "practice"]
        )
        let realms = Set(laws.world.realms.map(\.id))
        let patrons = Set(laws.world.patrons.map(\.id))
        let outcomes = Set(laws.choices.map(\.id))
        let phases = Set(laws.rules.phases.map(\.id))
        guard Set(factions.map(\.id)) == realms,
            Set(secrets.map(\.id)) == realms,
            Set(people.map(\.id)) == patrons,
            people.allSatisfy({ patrons.contains($0.kin) }),
            factions.allSatisfy({ outcomes.contains($0.vow) }),
            Set(bosses.map(\.id)) == Set(courts.map(\.id)),
            bosses.allSatisfy({
                (10...90).contains($0.threshold) && (0...30).contains($0.bonus)
                    && $0.moves.count == 3 && $0.moves.allSatisfy { $0.valid }
            }),
            Set(combos.map(\.id)) == phases,
            combos.allSatisfy({ (1...20).contains($0.value) }),
            Set(translations.map(\.id)) == phases
        else { throw CocoaError(.fileReadCorruptFile) }
    }
}
