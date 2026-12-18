//
//  SpiritTrials.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 18.12.26.
//

import Foundation

nonisolated struct SpiritTrials {
    struct Court: Codable, Identifiable {
        let id, judge: String
    }
    struct Place: Codable, Identifiable {
        let id, name, realm, law: String
        let shift, rank: Int
        let path, clue, offering: String
    }
    struct TaskEntry: Codable, Identifiable {
        let id, patron, body: String
        let chapter: Int
    }
    struct Relic: Codable, Identifiable {
        let id, name, phase, lore: String
    }
    struct Spirit: Codable, Identifiable {
        let id, name, kind, phase, second, motive: String
        enum Temper: String, Codable { case watch, pursue, counter, flank }
        let intent: SpiritMind.Intent
        let summons: Bool
        let courage: Double
        let temper: Temper
        let hp, attack, polarity, perception: Int
        let speed: Double
    }
    struct Ending: Codable, Identifiable {
        let id, name: String
    }
    struct Stage: Identifiable {
        let map: RealmMap
        let place: Place
        let spirit: Spirit
        let quest: TaskEntry
        let relic: Relic
        let realm: SixRealms.Realm
        let patron: SixRealms.Patron
        let judge: String?
        let boss: SpiritArchive.Boss?
        let voice: String
        var id: String { place.id }
    }

    static let bundled = Result { try SpiritTrials() }
    let bodies: [String: BossBody]
    let archive: SpiritArchive
    let laws: SpiritLaws
    let stages: [Stage]
    let endings: [Ending]

    init() throws {
        let designs: [BossBody] = try SixRealms.read("boss_bodies")
        bodies = Dictionary(uniqueKeysWithValues: designs.map { ($0.id, $0) })
        let rules = try SpiritLaws()
        laws = rules
        let courts: [Court] = try SixRealms.read("underworld_courts")
        let records = try SpiritArchive(rules, courts: courts)
        archive = records
        let places: [Place] = try SixRealms.read("dungeons")
        let maps: [RealmMap] = try SixRealms.read("realm_maps")
        let quests: [TaskEntry] = try SixRealms.read("quests")
        let relics: [Relic] = try SixRealms.read("artifacts")
        let foes: [Spirit] = try SixRealms.read("spirits")
        endings = try SixRealms.read("world_events")
        let phases = Set(rules.rules.phases.map(\.id))
        guard designs.allSatisfy({ $0.valid }),
            Set(designs.map { $0.weapon }).count == designs.count,
            Set(places.map { $0.id }).isSubset(of: Set(designs.map { $0.id })),
            places.count == 16, maps.count == places.count,
            quests.count == places.count, relics.count == places.count,
            foes.count == places.count, courts.count == 10,
            Set(courts.map(\.id))
                == Set(places.filter { $0.realm == "hell" }.map(\.id))
        else { throw CocoaError(.fileReadCorruptFile) }
        let catalog = rules.world.codex
        let references: [SixRealms.Entry.Category: Set<String>] = [
            .deity: Set(rules.world.patrons.map(\.id)),
            .spirit: Set(foes.map(\.id)),
            .realm: Set(rules.world.realms.map(\.id)),
            .court: Set(courts.map(\.id)),
            .seal: phases, .artifact: Set(relics.map(\.id)),
        ]
        for (category, keys) in references {
            let entries = catalog.filter { $0.category == category }
            guard Set(entries.map(\.ref)) == keys,
                entries.allSatisfy({ $0.id == category.rawValue + "." + $0.ref }
                )
            else { throw CocoaError(.fileReadCorruptFile) }
        }
        stages = try places.map { place in
            guard let map = maps.first(where: { $0.id == place.id }),
                phases.contains(map.keyPhase),
                let quest = quests.first(where: { $0.id == place.id }),
                (0...3).contains(quest.chapter),
                let relic = relics.first(where: { $0.id == place.id }),
                let foe = foes.first(where: { $0.id == place.id }),
                let realm = rules.world.realms.first(where: {
                    $0.id == place.realm
                }),
                let patron = rules.world.patrons.first(where: {
                    $0.id == quest.patron
                }),
                let person = records.people.first(where: { $0.id == patron.id }
                ),
                [foe.phase, foe.second, relic.phase].allSatisfy(
                    phases.contains
                ),
                rules.ranks.indices.contains(place.rank),
                (2...8).contains(foe.perception),
                (30...250).contains(foe.speed), (1...999).contains(foe.hp),
                (1...100).contains(foe.attack)
            else { throw CocoaError(.fileReadCorruptFile) }
            _ = try map.definition(name: place.name)
            return Stage(
                map: map,
                place: place,
                spirit: foe,
                quest: quest,
                relic: relic,
                realm: realm,
                patron: patron,
                judge: courts.first { $0.id == place.id }?.judge,
                boss: records.bosses.first { $0.id == place.id },
                voice: person.name
            )
        }
    }

    func next(_ state: SpiritJourney) -> Stage? {
        stages.first { !state.completed.contains($0.id) }
    }

    func ending(_ state: SpiritJourney) -> String? {
        let key = laws.choices.max {
            state.history[$0.id, default: 0] < state.history[$1.id, default: 0]
        }?.id
        let verdict =
            state.trust["yarma", default: 0] > state.trust["yan", default: 0]
            ? "ally" : "judge"
        return [key, verdict].compactMap { id in
            endings.first { $0.id == id }?.name
        }.joined(separator: "\n\n")
    }
}

nonisolated extension SpiritJourney {
    mutating func enter(_ db: SpiritTrials) {
        guard !active, !fallen, let stage = db.next(self) else { return }
        discoverPlace(stage)
        active = true
        round = 0
        wounds = 0
        previous = nil
        armor = stage.judge != nil
        checkpoint = nil
        shift(stage.place.shift, db.laws)
        let standing = history["faction." + stage.realm.id, default: 0]
        if standing >= 2 { shield = max(1, shield) }
        if standing <= -2 { armor = true }
        if prepared { armor = false }
        prepared = false
        message = stage.patron.line
    }

    func targets(_ stage: SpiritTrials.Stage) -> [String] {
        wounds * 100 >= stage.spirit.hp * (stage.boss?.threshold ?? 50)
            ? [stage.spirit.second, stage.spirit.phase] : [stage.spirit.phase]
    }

    func canResolve(_ id: String, _ db: SpiritTrials) -> Bool {
        guard active, let stage = db.next(self) else { return false }
        let hp = stage.spirit.hp
        let weak = (hp - wounds) * 100 <= hp * db.laws.gate.threshold
        let soul = stock["soul", default: 0]
        switch id {
        case "defeat": return wounds >= hp
        case "seal":
            return weak && !armor && previous != nil
                && stock["qi", default: 0] >= db.laws.gate.cost
        case "free": return weak && soul >= 8
        case "banish": return weak && polarity > 0
        case "cleanse":
            return weak && abs(polarity) <= db.laws.rules.balance.center
        case "soothe":
            return soul >= 16
                && (weak || (round == 0 && polarity < 0 && stage.judge == nil))
        default: return false
        }
    }

    mutating func finish(_ id: String, _ db: SpiritTrials) -> Int {
        guard canResolve(id, db), let stage = db.next(self),
            let choice = db.laws.choices.first(where: { $0.id == id })
        else { return 0 }
        if id == "seal" { add("qi", -db.laws.gate.cost, db.laws) }
        if id == "soothe" { add("soul", -16, db.laws) }
        if id == "free" { add("soul", -8, db.laws) }
        resolve(choice, patron: stage.patron.id, stage: stage.id, laws: db.laws)
        stock[stage.realm.id, default: 0] += 1
        if let faction = db.archive.factions.first(where: {
            $0.id == stage.realm.id
        }) {
            history["faction." + faction.id, default: 0] +=
                faction.vow == id ? 2 : -1
        }
        points += db.archive.rewards["trial", default: 5]
        discoverGuardian(stage)
        record("artifact." + stage.id)
        artifact = stage.id
        shield = 0
        summon = 0
        return choice.xp
    }
}

nonisolated extension SpiritJourney {
    mutating func completeChapter(_ boss: String, _ db: SpiritTrials) {
        let key = "chapter." + boss
        guard history[key] == nil else { return }
        history[key] = 1
        trust["yarma", default: 0] += 1
        add("karma", db.archive.rewards["trial", default: 5], db.laws)
    }
}
