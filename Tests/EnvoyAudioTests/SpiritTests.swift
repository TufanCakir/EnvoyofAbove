import Foundation
import Testing
@testable import EnvoyAudioCore

@Test func cycles() throws {
    let rules = try SpiritTrials().laws.rules
    for phase in rules.phases {
        #expect(rules.multiplier(phase.id, against: [phase.controls], after: nil) > 1)
        #expect(rules.multiplier(phase.controls, against: [phase.id], after: nil) < 1)
        #expect(rules.multiplier(phase.feeds, against: [], after: phase.id) > 1)
    }
}

@Test func journey() throws {
    let db = try SpiritTrials()
    var state = SpiritJourney()
    for stage in db.stages {
        for _ in 0..<18 { state.meditate(db.laws) }
        state.enter(db)
        for turn in 0..<40 where state.active && state.wounds < stage.spirit.hp {
            let seal = db.laws.rules.seals[turn % 5]
            let previous = state.previous
            let cast = state.spend(seal, in: stage, db: db)
            let damage = state.strikeGuardian(base: cast ? Double(seal.power) : 22,
                phase: cast ? seal.id : nil, after: previous, spell: cast, stage: stage, db: db)
            #expect(damage > 0)
        }
        #expect(state.finish("defeat", db) > 0)
        #expect(state.finish("defeat", db) == 0)
        let data = try JSONEncoder().encode(state)
        #expect(try JSONDecoder().decode(SpiritJourney.self, from: data) == state)
    }
    #expect(state.completed.count == 16)
    #expect(db.next(state) == nil)
}

@Test func vowsAndDeath() throws {
    let db = try SpiritTrials()
    var state = SpiritJourney()
    state.rite("offer", db)
    state.sign("city", db.laws)
    state.enter(db)
    #expect(state.finish("seal", db) == 0)
    let activeForm = state.manifest(db.laws)
    let form = try #require(activeForm)
    #expect(form.duration > 0)
    let second = state.manifest(db.laws)
    #expect(second == nil)
    state.wounds = 60
    #expect(state.finish("free", db) > 0)
    #expect(state.history["kept"] == 1)
    state.enter(db)
    state.die(in: db.stages[1].realm.id, db.laws)
    #expect(state.fallen)
    #expect(state.completed == ["market"])
}

@Test func evidenceChangesAlliancesOnce() throws {
    let db = try SpiritTrials()
    var state = SpiritJourney()
    state.explore(db, hidden: false)
    state.explore(db, hidden: true)
    var court = state
    court.arbitrate(db, publish: true)
    state.arbitrate(db, publish: false)
    #expect(court.trust["yan"] == 1)
    #expect(state.trust["yarma"] == 1)
    #expect(state.prepared)
    #expect(court.stock["karma"] == 5)
    let saved = court
    court.arbitrate(db, publish: false)
    #expect(saved == court)
    state.enter(db)
    #expect(state.incoming(10, stage: db.stages[0], db: db) == 0)
    #expect(state.incoming(10, stage: db.stages[0], db: db) > 0)
}

@Test func allResolutions() throws {
    let db = try SpiritTrials()
    for choice in db.laws.choices {
        var state = SpiritJourney()
        state.enter(db)
        state.previous = "metal"
        state.polarity = choice.id == "banish" ? 22 : 0
        state.wounds = choice.id == "defeat" ? 64 : 60
        #expect(state.finish(choice.id, db) == choice.xp)
        #expect(state.finish(choice.id, db) == 0)
        #expect(state.history[choice.id] == 1)
        if choice.id == "seal" {
            state.release("market", recruit: true, laws: db.laws)
            #expect(state.companion == "market")
            #expect(state.bound.isEmpty)
        }
    }
}

@Test func musicAndPresentation() throws {
    let db = try SpiritTrials()
    let tracks = try MusicSynth.titles(bundle: .module)
    let audio: [SpiritTrials.Ending] = try SixRealms.read("audio_profiles")
    let colors: [SpiritTrials.Ending] = try SixRealms.read("visual_profiles")
    #expect(audio.allSatisfy { tracks.contains($0.name) })
    #expect(Set(db.stages.map(\.id)).isSubset(of: Set(audio.map(\.id))))
    #expect(Set(db.laws.world.realms.map(\.id)) == Set(colors.map(\.id)))
}

@Test func noFreeProgressFromRepeatedMeditation() throws {
    let db = try SpiritTrials()
    var state = SpiritJourney()
    for _ in 0..<120 { state.meditate(db.laws) }
    #expect(state.points == 1)
    #expect(state.stock["divine"] == nil)
    for pool in db.laws.rules.pools.values {
        #expect(state.stock[pool.id, default: 0] <= pool.capacity)
    }
}

@Test func realmRoutes() throws {
    let db = try SpiritTrials()
    #expect(Set(db.stages.map { $0.map.rows }).count == 16)
    for stage in db.stages {
        let layout = stage.map
        let map = try Dungeon(layout.definition(name: stage.place.name), seed: 1)
        for point in [layout.shrine, layout.trail, layout.secret, layout.guardian, layout.gate, layout.escort,
                      layout.chest, layout.passage, layout.landing, layout.hazard] {
            let index = layout.index(point)
            #expect(map.route(to: index)[map.start] >= 0)
            #expect(map.canStand(at: map.center(index), radius: 22))
        }
    }
}

@Test func courtPatterns() throws {
    let db = try SpiritTrials()
    let bosses = db.archive.bosses
    #expect(Set(bosses.map { $0.moves[0].shape }).count == 10)
    for boss in bosses {
        #expect(Set(boss.moves.map(\.shape)).count == 3)
        for move in boss.moves {
            let areas = move.areas(from: .zero, to: CGPoint(x: 115, y: 37))
            #expect(!areas.isEmpty)
            #expect(areas.allSatisfy { !$0.path.isEmpty })
            #expect(!areas.contains { $0.contains(CGPoint(x: 800, y: 800)) })
        }
    }
}

@Test func campaignAffinities() throws {
    let rules = try SpiritTrials().laws.rules
    let ids = Set(rules.phases.map(\.id))
    let cards = try GameJSON.loadCards(bundle: .module)
    let rooms = try DungeonEncounters(bundle: .module)
    #expect(cards.allSatisfy { ids.contains($0.phase ?? "") })
    #expect((rooms.enemies.types + rooms.bosses.map(\.boss)).allSatisfy { ids.contains($0.phase ?? "") })
}

@Test func legacySaveAndRebirth() throws {
    let db = try SpiritTrials()
    var state = SpiritJourney()
    state.enter(db)
    let encoded = try JSONEncoder().encode(state)
    var legacy = try #require(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
    legacy["turns"] = 2
    legacy["cooldown"] = ["metal": 1]
    let restored = try JSONDecoder().decode(SpiritJourney.self, from: JSONSerialization.data(withJSONObject: legacy))
    #expect(restored == state)
    for realm in db.laws.world.realms {
        var path = restored
        path.checkpoint = .init(id: "market", x: 120, y: -320, health: 37)
        path.die(in: realm.id, db.laws)
        #expect(path.fallen && !path.active && path.checkpoint == nil)
        #expect(path.stock["life"] == db.laws.returns.first { $0.id == realm.id }?.life)
        #expect(path.completed == restored.completed)
    }
}

@Test func ritualAndSealInCombat() throws {
    let db = try SpiritTrials()
    let stage = db.stages[0]
    var state = SpiritJourney()
    state.enter(db)
    state.rite("shield", db)
    #expect(state.incoming(10, stage: stage, db: db) == 0)
    #expect(state.incoming(10, stage: stage, db: db) == 0)
    #expect(state.incoming(10, stage: stage, db: db) > 0)
    let seal = try #require(db.laws.rules.seals.first { $0.id == "fire" })
    state.armor = true
    let paid = state.spend(seal, in: stage, db: db)
    #expect(paid)
    _ = state.strikeGuardian(base: 26, phase: seal.id, after: nil, spell: true, stage: stage, db: db)
    #expect(!state.armor)
    #expect(!state.canResolve("seal", db))
    _ = state.strikeGuardian(base: 160, phase: nil, after: nil, spell: false, stage: stage, db: db)
    #expect(state.canResolve("seal", db))
    #expect(state.finish("seal", db) > 0)
    #expect(state.bound == ["market"])
}

@Test func archiveMigrationAndOfflineContent() throws {
    let db = try SpiritTrials()
    let entries = db.laws.world.codex
    #expect(Set(entries.map(\.category)) == Set(SixRealms.Entry.Category.allCases))
    var legacy = SpiritJourney()
    #expect(legacy.discoveries == nil)
    legacy.completed = db.stages.map(\.id)
    legacy.history = ["path.market": 1, "death": 1]
    for seal in db.laws.rules.seals { legacy.upgrades[seal.id] = 1 }
    legacy.restoreDiscoveries(db)
    #expect(legacy.discoveries == Set(entries.map(\.id)))
    let data = try JSONEncoder().encode(legacy)
    #expect(try JSONDecoder().decode(SpiritJourney.self, from: data) == legacy)
    for entry in entries {
        #expect(!entry.body.isEmpty && !entry.englishBody.isEmpty)
    }
    let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Envoy of Above")
    let files = try #require(FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil))
    var checked = 0
    for case let file as URL in files where ["json", "swift"].contains(file.pathExtension) {
        let contents = try String(contentsOf: file, encoding: .utf8)
        for token in ["http://", "https://", "openURL", "WKWebView", "SFSafariViewController", "UIApplication.shared.open"] {
            #expect(!contents.localizedCaseInsensitiveContains(token), "\(file.lastPathComponent) \(token)")
        }
        checked += 1
    }
    #expect(checked > 70)
}

@Test func rejectedResources() throws {
    #expect(throws: CocoaError.self) {
        let _: [BossBody] = try SixRealms.read("missing-judge-data")
    }
    let db = try SpiritTrials()
    #expect(Set(db.bodies.values.map(\.weapon)).count == 19)
    let data = try JSONEncoder().encode(db.stages[0].map)
    var fields = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
    fields["landing"] = [-1, 200]
    let map = try JSONDecoder().decode(RealmMap.self, from: JSONSerialization.data(withJSONObject: fields))
    #expect(throws: (any Error).self) { try map.definition(name: "Invalid") }
}

@Test func spiritDecisions() throws {
    let db = try SpiritTrials()
    let neutral = try #require(db.stages.first { $0.spirit.intent == .neutral })
    var mind = SpiritMind()
    let sense = SpiritMind.Sense(visible: true, threatened: false, casting: false, ally: true,
        second: false, hazard: true, opposed: false, depleted: false, distance: 1, life: 1, range: 1)
    mind.update(sense, spirit: neutral.spirit, elapsed: 1)
    #expect(mind.state == .idle)
    mind.provoked = true
    mind.update(sense, spirit: neutral.spirit, elapsed: 1)
    #expect(mind.state == .alert)
    mind.update(sense, spirit: neutral.spirit, elapsed: 1)
    #expect(mind.state == .dodge)
    for end in [SpiritMind.State.sealed, .pacified] {
        mind.set(end)
        mind.update(sense, spirit: neutral.spirit, elapsed: 10)
        #expect(mind.state == end)
    }
}

@Test(arguments: [729, 1812, 4103])
func guardianCosts(seed: Int) throws {
    let db = try SpiritTrials()
    var state = SpiritJourney()
    var hits = 0
    var paid = 0
    for (index, stage) in db.stages.enumerated() {
        state.enter(db)
        state.explore(db, hidden: false)
        for turn in 0..<90 where state.wounds < stage.spirit.hp {
            let previous = state.previous
            let seal = db.laws.rules.seals[(seed + turn + index) % 5]
            let use = seed == 1812 || (seed == 4103 && turn.isMultiple(of: 3))
            let cast = use && state.spend(seal, in: stage, db: db)
            if cast { paid += 1 }
            _ = state.strikeGuardian(base: cast ? Double(seal.power) : 22,
                phase: cast ? seal.id : nil, after: previous, spell: cast, stage: stage, db: db)
            hits += 1
        }
        #expect(state.finish("defeat", db) > 0)
    }
    #expect(state.completed.count == 16)
    print("Guardian budget", seed, hits, paid)
}
