//
//  SpiritCombat.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 18.12.26.
//

import Foundation

nonisolated extension SpiritJourney {
    func cost(of seal: SpiritRules.Seal, in stage: SpiritTrials.Stage?) -> Int {
        seal.cost + (stage?.id == "peak" ? min(12, round) : 0)
    }

    /// Payment and polarity happen at cast time. Hit reactions require a confirmed collision.
    mutating func spend(
        _ seal: SpiritRules.Seal,
        in stage: SpiritTrials.Stage?,
        db: SpiritTrials
    ) -> Bool {
        let amount = cost(of: seal, in: stage)
        guard !fallen, stock["qi", default: 0] >= amount else { return false }
        add("qi", -amount, db.laws)
        shift(seal.shift, db.laws)
        record("seal." + seal.id)
        previous = seal.id
        return true
    }

    mutating func strikeGuardian(
        base: Double,
        phase: String?,
        after prior: String?,
        spell: Bool,
        stage: SpiritTrials.Stage,
        db: SpiritTrials
    ) -> Int {
        guard active, db.next(self)?.id == stage.id, wounds < stage.spirit.hp,
            base.isFinite, base > 0
        else { return 0 }
        let rules = db.laws.rules
        let balanced = abs(polarity) <= rules.balance.center
        var strength = min(10000, base)
        if let phase {
            strength *= rules.multiplier(
                phase,
                against: targets(stage),
                after: prior
            )
            if let relic = db.stages.first(where: { $0.id == artifact }),
                relic.relic.phase == phase
            {
                strength += Double(db.archive.blessings["relic", default: 6])
            }
            if spell
                && rules.phases.contains(where: {
                    $0.id == prior && $0.feeds == phase
                }),
                let combo = db.archive.combos.first(where: { $0.id == prior })
            {
                add("qi", rules.reaction.refund, db.laws)
                strength += Double(combo.value)
                points += db.archive.rewards["combo", default: 1]
                message = combo.name ?? ""
            }
            if phase == "fire" {
                armor = false
                if stage.id == "market" { strength /= 2 }
            }
        }
        let rank = db.laws.ranks.last { $0.points <= points }
        strength += Double(rank?.bonus ?? 0)
        if balanced { strength += Double(rules.balance.bonus) }
        strength += Double(max(0, spell ? -polarity : polarity)) / 9
        if summon > 0 {
            strength += Double(db.archive.status["summon", default: 8])
            summon -= 1
        }
        if companion != nil {
            strength += Double(db.archive.status["companion", default: 4])
        }
        round += 1
        let remaining = stage.spirit.hp - wounds
        let damage = min(
            remaining,
            max(1, Int(strength * (armor ? 0.25 : 0.5)))
        )
        wounds += damage
        if targets(stage).count > 1 { armor = false }
        if stage.id == "ink" && round.isMultiple(of: 3)
            && wounds < stage.spirit.hp
        {
            armor = true
        }
        return damage
    }

    mutating func incoming(
        _ base: Double,
        stage: SpiritTrials.Stage,
        db: SpiritTrials
    ) -> Double {
        guard active, base > 0 else { return base }
        let key = "counter." + stage.id
        history[key, default: 0] += 1
        let hit = history[key, default: 0]
        var amount = base
        if targets(stage).count > 1 { amount += Double(stage.boss?.bonus ?? 4) }
        switch stage.id {
        case "ferry": add("soul", -2, db.laws)
        case "ice" where hit.isMultiple(of: 3): add("qi", -20, db.laws)
        case "bell" where hit.isMultiple(of: 3): amount *= 2
        case "scale": amount += Double(abs(polarity) / 5)
        case "kiln": shield = 0
        case "toll":
            if stock["karma", default: 0] >= 5 {
                add("karma", -5, db.laws)
            } else {
                amount += 8
            }
        case "twins" where abs(polarity) <= db.laws.rules.balance.center:
            amount *= 0.4
        case "wheel": shift(-2 * polarity, db.laws)
        case "tide": shift(-db.laws.rules.balance.drift, db.laws)
        case "hearth":
            amount += Double(min(12, history["broken", default: 0] * 2))
        default: break
        }
        if history["clue." + stage.id] != nil
            && history["ward." + stage.id] == nil
        {
            history["ward." + stage.id] = 1
            return 0
        }
        if shield > 0 {
            shield -= 1
            return 0
        }
        if stock["qi", default: 0] < 15 { amount += 3 }
        if polarity < 0 && stage.realm.id == "hell" {
            amount -= Double(db.archive.status["resistance", default: 3])
        }
        return max(
            1,
            amount - Double(stock["soul", default: 0] / 20)
                - Double(max(0, polarity) / 30)
        )
    }
}
