//
//  SpiritRules.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 18.12.26.
//

import Foundation

nonisolated struct SpiritRules {
    struct Phase: Codable, Identifiable {
        let id, name, feeds, controls: String
    }

    struct Seal: Codable, Identifiable {
        let id, name, patron, effect, rarity: String
        let tone: Double
        let tint: String
        let shift, cost, power, cooldown, duration, limit: Int
    }

    struct Pool: Codable, Identifiable {
        let id, name: String
        let capacity, regen, cost, modifier: Int
    }

    struct Balance: Codable, Identifiable {
        let id: String
        let maximum, center, bonus, drift: Int
    }

    struct Reaction: Codable, Identifiable {
        let id: String
        let control, resist, chain: Double
        let refund: Int
    }

    let phases: [Phase]
    let seals: [Seal]
    let pools: [String: Pool]
    let balance: Balance
    let reaction: Reaction

    init(_ world: SixRealms) throws {
        phases = try SixRealms.read("wu_xing")
        seals = try SixRealms.read("talismans")
        let resources: [Pool] = try SixRealms.read("spiritual_energy")
        pools = Dictionary(uniqueKeysWithValues: resources.map { ($0.id, $0) })
        let polarities: [Balance] = try SixRealms.read("yin_yang")
        let cycles: [Reaction] = try SixRealms.read("elemental_reactions")
        let ids = Set(phases.map(\.id))
        guard let polarity = polarities.first, let cycle = cycles.first,
            ids == ["wood", "fire", "earth", "metal", "water"],
            Set(seals.map(\.id)) == ids,
            Set(pools.keys) == ["life", "qi", "divine", "soul", "karma"],
            resources.allSatisfy({
                (1...999).contains($0.capacity) && (0...100).contains($0.regen)
            }),
            phases.allSatisfy({
                ids.contains($0.feeds) && ids.contains($0.controls)
            }),
            seals.allSatisfy({ seal in
                world.patrons.contains { $0.id == seal.patron }
                    && (1...100).contains(seal.cost)
                    && (80...1500).contains(seal.tone) && seal.tint.count == 7
            }), (1...100).contains(polarity.maximum),
            [cycle.chain, cycle.resist, cycle.control].allSatisfy({
                (0.1...5).contains($0)
            })
        else { throw CocoaError(.fileReadCorruptFile) }
        balance = polarity
        reaction = cycle
    }

    func multiplier(
        _ phase: String,
        against targets: [String],
        after previous: String?
    ) -> Double {
        var factor =
            phases.contains { $0.id == previous && $0.feeds == phase }
            ? reaction.chain : 1
        for target in phases where targets.contains(target.id) {
            if target.controls == phase || target.id == phase {
                factor *= reaction.resist
            }
            if phases.contains(where: {
                $0.id == phase && $0.controls == target.id
            }) {
                factor *= reaction.control
            }
        }
        return factor
    }
}
