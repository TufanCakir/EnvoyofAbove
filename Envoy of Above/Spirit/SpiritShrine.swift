//
//  SpiritShrine.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 18.12.26.
//

import Foundation

nonisolated extension SpiritJourney {
    mutating func rite(_ id: String, _ db: SpiritTrials) {
        guard !fallen, let stage = db.next(self),
            let rite = db.laws.rites.first(where: { $0.id == id }),
            stock["qi", default: 0] >= rite.cost
        else { return }
        let laws = db.laws
        switch id {
        case "offer":
            let key = "offering." + stage.id
            trust[stage.patron.id, default: 0] += history[key] == 1 ? 2 : 1
            history[key] = 0
        case "honor": add("soul", 12, laws)
        case "bless":
            guard contract != nil else { return }
            add("divine", db.archive.blessings["favor", default: 20], laws)
            shift(10, laws)
        case "expel":
            if active { armor = false } else { prepared = true }
        case "call": summon = 3
        case "cleanse": polarity = 0
        case "shield": shield = 2
        default: return
        }
        add("qi", -rite.cost, laws)
        message = rite.name
    }

    mutating func upgrade(_ seal: SpiritRules.Seal, _ db: SpiritTrials) {
        let cost = db.archive.blessings["upgrade", default: 5]
        guard !active, !fallen, upgrades[seal.id, default: 0] < seal.limit,
            stock["karma", default: 0] >= cost,
            trust["yarma", default: 0] > 0 || trust[seal.patron, default: 0] > 0
        else { return }
        add("karma", -cost, db.laws)
        record("seal." + seal.id)
        upgrades[seal.id, default: 0] += 1
        points += db.archive.rewards["study", default: 2]
    }

    mutating func release(_ id: String, recruit: Bool, laws: SpiritLaws) {
        guard !active, let index = bound.firstIndex(of: id) else { return }
        bound.remove(at: index)
        if recruit {
            companion = id
        } else {
            add("soul", 10, laws)
            history["free", default: 0] += 1
        }
    }
}

nonisolated extension SpiritJourney {
    mutating func explore(_ db: SpiritTrials, hidden: Bool) {
        guard !fallen, let stage = db.next(self) else { return }
        let key = (hidden ? "clue." : "path.") + stage.id
        guard history[key] == nil else { return }
        if hidden {
            guard history["path." + stage.id] != nil,
                points >= db.laws.ranks[stage.place.rank].points,
                polarity < 0 || artifact != nil
            else { return }
            if let artifact, history["study." + artifact] == nil {
                history["study." + artifact] = 1
                points += db.archive.rewards["study", default: 2]
            }
            history[key] = 1
            message = stage.place.clue
            trust[stage.patron.id, default: 0] += 1
        } else {
            history[key] = 1
            record("yin")
            history["offering." + stage.id] = 1
            points += 2
            shift(-db.laws.rules.balance.drift, db.laws)
            add("soul", 6, db.laws)
            message = stage.realm.site
        }
    }

    mutating func arbitrate(_ db: SpiritTrials, publish: Bool) {
        guard !fallen, let stage = db.next(self),
            history["clue." + stage.id] != nil,
            history["verdict." + stage.id] == nil
        else { return }
        history["verdict." + stage.id] = 1
        history[publish ? "public" : "private", default: 0] += 1
        trust["yarma", default: 0] += publish ? -1 : 1
        trust["yan", default: 0] += publish ? 1 : -1
        history["faction." + stage.realm.id, default: 0] += publish ? 1 : -1
        if publish {
            add("karma", 5, db.laws)
        } else if active {
            armor = false
        } else {
            prepared = true
        }
        points += 2
    }
}
