//
//  SpiritJourney.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 18.12.26.
//

import Foundation

nonisolated struct SpiritLaws {
    struct Contract: Codable, Identifiable {
        let id, vow: String
        let trust, breach, blessing: Int
    }
    struct Form: Codable, Identifiable {
        let id, phase: String
        let cost, duration, power: Int
        let speed, arc, reach: Double
        let tint: String
    }
    struct Rank: Codable, Identifiable {
        let id, name: String
        let points, bonus: Int
        let technique: String
    }
    struct Choice: Codable, Identifiable {
        let id, name: String
        let soul, echo, xp: Int
    }
    struct Return: Codable, Identifiable {
        let id, line: String
        let shift, life: Int
    }
    struct Rite: Codable, Identifiable {
        let id, name: String
        let cost: Int
    }
    struct Gate: Codable, Identifiable {
        let id: String
        let threshold, cost: Int
    }
    let rules: SpiritRules
    let world: SixRealms
    let contracts: [Contract]
    let forms: [Form]
    let ranks: [Rank]
    let choices: [Choice]
    let returns: [Return]
    let rites: [Rite]
    let gate: Gate

    init() throws {
        let cosmos = try SixRealms.bundled.get()
        world = cosmos
        rules = try SpiritRules(cosmos)
        contracts = try SixRealms.read("divine_contracts")
        forms = try SixRealms.read("manifestations")
        ranks = try SixRealms.read("cultivation")
        choices = try SixRealms.read("karma")
        returns = try SixRealms.read("reincarnation")
        rites = try SixRealms.read("rituals")
        let gates: [Gate] = try SixRealms.read("sealing_rules")
        let people = Set(cosmos.patrons.map(\.id))
        let phases = Set(rules.phases.map(\.id))
        let outcomes = Set(choices.map(\.id))
        guard let first = gates.first, (1...90).contains(first.threshold),
            Set(contracts.map(\.id)) == people, Set(forms.map(\.id)) == people,
            Set(returns.map(\.id)) == Set(cosmos.realms.map(\.id)),
            contracts.allSatisfy({ outcomes.contains($0.vow) }),
            forms.allSatisfy({
                phases.contains($0.phase) && (1...10).contains($0.duration)
                    && (1...360).contains($0.arc)
                    && (0.5...2).contains($0.reach)
                    && (0.5...2).contains($0.speed)
                    && (1...60).contains($0.cost)
            }),
            ranks.first?.points == 0,
            ranks.map(\.points) == ranks.map(\.points).sorted()
        else { throw CocoaError(.fileReadCorruptFile) }
        gate = first
    }
}

nonisolated struct SpiritJourney: Codable, Equatable, Sendable {
    var version = 1
    var completed: [String] = []
    // Optional for saves from before the discovery ledger was introduced.
    var discoveries: Set<String>?

    mutating func record(_ key: String) {
        if discoveries == nil { discoveries = [] }
        discoveries?.insert(key)
    }

    mutating func restoreDiscoveries(_ db: SpiritTrials) {
        if history.keys.contains(where: { $0.hasPrefix("path.") }) {
            record("yin")
        }
        if history["death", default: 0] > 0 { record("wheel") }
        for stage in db.stages where completed.contains(stage.id) {
            discoverPlace(stage)
            discoverGuardian(stage)
            record("artifact." + stage.id)
        }
        if active, let stage = db.next(self) { discoverPlace(stage) }
        for seal in db.laws.rules.seals
        where upgrades[seal.id] != nil || previous == seal.id {
            record("seal." + seal.id)
        }
    }

    mutating func discoverPlace(_ stage: SpiritTrials.Stage) {
        record("realm." + stage.realm.id)
        record("deity." + stage.patron.id)
        if stage.judge != nil {
            record("court." + stage.id)
            record("judges")
        }
        if stage.id == "market" {
            record("fiction")
            record("deity.yarma")
        }
        if stage.id == "ferry" { record("wuxing") }
        if stage.id == "wheel" { record("variant") }
        switch stage.patron.id {
        case "mazu": record("sea")
        case "zhong": record("hunter")
        case "nezha": record("lotus")
        default: break
        }
    }

    mutating func discoverGuardian(_ stage: SpiritTrials.Stage) {
        record("spirit." + stage.id)
    }
    var stock = ["life": 100, "qi": 100, "soul": 20]
    var trust: [String: Int] = [:]
    var history: [String: Int] = [:]
    var upgrades: [String: Int] = [:]
    struct Checkpoint: Codable, Equatable, Sendable {
        let id: String
        let x, y, health: Double
    }
    var checkpoint: Checkpoint?
    var bound: [String] = []
    var companion: String?
    var artifact: String?
    var contract: String?
    var previous: String?
    var polarity = 0
    var points = 0
    var shield = 0
    var summon = 0
    var wounds = 0
    var armor = true
    var prepared = false
    var round = 0
    var active = false
    var fallen = false
    var message = ""

    mutating func add(_ id: String, _ amount: Int, _ laws: SpiritLaws) {
        guard let pool = laws.rules.pools[id] else { return }
        stock[id] = max(0, min(pool.capacity, stock[id, default: 0] + amount))
    }

    mutating func shift(_ value: Int, _ laws: SpiritLaws) {
        let limit = laws.rules.balance.maximum
        polarity = max(-limit, min(limit, polarity + value))
    }

    mutating func meditate(_ laws: SpiritLaws, practice: Int = 1) {
        guard !fallen else { return }
        for pool in laws.rules.pools.values
        where pool.id != "life" && (pool.id != "divine" || contract != nil) {
            add(pool.id, pool.regen * pool.modifier, laws)
        }
        shift(-polarity / 2, laws)
        let key = "practice." + String(completed.count)
        if history[key] == nil {
            points += practice
            history[key] = 1
        }
    }

    mutating func sign(_ id: String, _ laws: SpiritLaws) {
        guard !fallen, contract != id,
            let rule = laws.contracts.first(where: { $0.id == id }),
            trust[id, default: 0] >= rule.trust
        else { return }
        if let old = contract {
            trust[old, default: 0] -= 1
            history["broken", default: 0] += 1
        }
        contract = id
        add("divine", rule.blessing, laws)
        shift(laws.rules.balance.drift, laws)
    }

    mutating func manifest(_ laws: SpiritLaws) -> SpiritLaws.Form? {
        guard !fallen,
            let form = laws.forms.first(where: { $0.id == contract }),
            stock["divine", default: 0] >= form.cost
        else { return nil }
        add("divine", -form.cost, laws)
        return form
    }

    mutating func die(in realm: String, _ laws: SpiritLaws) {
        guard let fate = laws.returns.first(where: { $0.id == realm }) else {
            return
        }
        active = false
        record("wheel")
        fallen = true
        checkpoint = nil
        history["death", default: 0] += 1
        message = fate.line
        shift(fate.shift, laws)
        stock["life"] = fate.life
    }

    mutating func resolve(
        _ choice: SpiritLaws.Choice,
        patron: String,
        stage: String,
        laws: SpiritLaws
    ) {
        guard active, !completed.contains(stage) else { return }
        completed.append(stage)
        checkpoint = nil
        active = false
        history[choice.id, default: 0] += 1
        trust[patron, default: 0] += 1
        add("soul", choice.soul, laws)
        add("karma", choice.echo, laws)
        if choice.id == "seal" { bound.append(stage) }
        message = choice.name
        if let rule = laws.contracts.first(where: { $0.id == contract }) {
            if rule.vow == choice.id {
                trust[rule.id, default: 0] += 2
                history["kept", default: 0] += 1
                add("divine", rule.blessing, laws)
                message += String(localized: " · Eid erfüllt")
            } else {
                trust[rule.id, default: 0] -= rule.breach
                history["broken", default: 0] += 1
                contract = nil
                stock["divine"] = 0
                message += String(localized: " · Eid gebrochen")
            }
        }
    }
}
