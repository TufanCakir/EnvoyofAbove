import Foundation
import Testing
@testable import EnvoyAudioCore

struct SignalTests {
    @Test func resources() throws {
        #expect(GameJSON.missingResources(bundle: .module).isEmpty)
        let level = try GameJSON.hellArena.decode(LevelDefinition.self, bundle: .module)
        try level.validate()
        let cards = try GameJSON.loadCards(bundle: .module)
        #expect(Set(cards.map(\.effect.type)).count == 9)
        let attacks = try GameJSON.attacks.decode([AttackDefinition].self, bundle: .module)
        #expect(!attacks.isEmpty)
    }

    @Test func soundtrack() throws {
        let titles = try MusicSynth.titles(bundle: .module)
        #expect(!titles.isEmpty)
        for index in titles.indices {
            let track = try MusicSynth.renderBundledTrack(index: index, bundle: .module)
            #expect(track.title == titles[index])
            #expect(track.audio.starts(with: "RIFF".utf8))
            #expect(track.audio.count > 44)
            #expect(track.waveform.contains { $0 > 0 })
            #expect(track.waveform.allSatisfy { (0...1).contains($0) })
        }
        #expect(throws: CocoaError.self) {
            try MusicSynth.renderBundledTrack(index: titles.count, bundle: .module)
        }
    }

    @MainActor @Test func sharedSettings() throws {
        let suite = UUID().uuidString
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(false, forKey: "menuMusicEnabled")
        defaults.set(0.25, forKey: "menuMusicVolume")
        let music = GameMusic(defaults: defaults)
        #expect(!music.isEnabled)
        #expect(music.volume == 0.25)
        music.setEnabled(true)
        music.setVolume(1.5)
        let restored = GameMusic(defaults: defaults)
        #expect(restored.isEnabled)
        #expect(restored.volume == 1)
    }
}

struct DungeonTests {
    @Test func connectedMaps() throws {
        let level = try GameJSON.hellArena.decode(LevelDefinition.self, bundle: .module)
        let first = try Dungeon(level, seed: 0)
        #expect(try Dungeon(level, seed: 0).cells == first.cells)
        #expect(try Dungeon(level, seed: 1).cells != first.cells)
        for seed in UInt64(0)..<32 {
            let map = try Dungeon(level, seed: seed)
            #expect(map.canStand(at: map.center(map.start), radius: level.player.radius))
            #expect(!map.canStand(at: map.center(0), radius: level.player.radius))
            var visited = Set([map.start])
            var stack = [map.start]
            while let i = stack.popLast() {
                let x = i % map.columns
                let y = i / map.columns
                guard x > 0, x < map.columns - 1, y > 0, y < map.rows - 1 else {
                    Issue.record("Open outer boundary")
                    return
                }
                for j in [i - 1, i + 1, i - map.columns, i + map.columns] {
                    if Dungeon.walkable(map.cells[j]), visited.insert(j).inserted { stack.append(j) }
                }
            }
            #expect(visited.count == map.cells.filter(Dungeon.walkable).count)
        }
    }

    @Test func handDrawnMap() throws {
        let data = try GameJSON.hellArena.data(bundle: .module)
        var object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        object.removeValue(forKey: "generator")
        func make(_ rows: [String]) throws -> Dungeon {
            object["rooms"] = [rows]
            let data = try JSONSerialization.data(withJSONObject: object)
            return try Dungeon(JSONDecoder().decode(LevelDefinition.self, from: data))
        }
        let map = try make(["#####", "#@..#", "#P~*#", "#####"])
        #expect(map.columns == 5 && map.rows == 4)
        #expect(!map.canStand(at: map.center(11), radius: 5))
        #expect(!map.canStand(at: map.center(12), radius: 5))
        #expect(map.canStand(at: map.center(13), radius: 5))
        #expect(throws: CocoaError.self) { try make(["#####", "#@#.#", "#####"]) }
        #expect(throws: CocoaError.self) { try make(["#####", "#@?#", "#####"]) }
        #expect(throws: CocoaError.self) { try make(["#####", "#@@.#", "#####"]) }
    }
}

extension DungeonTests {
    @Test func encounters() throws {
        let level = try GameJSON.hellArena.decode(LevelDefinition.self, bundle: .module)
        let content = try DungeonEncounters(bundle: .module)
        var rooms = Set<String>()
        for seed in UInt64(0)..<32 {
            let map = try Dungeon(level, seed: seed, content: content)
            let repeated = try Dungeon(level, seed: seed, content: content)
            #expect(map.encounters == repeated.encounters)
            #expect(map.encounters[map.start] == nil)
            let route = map.route(to: map.start)
            var bosses = 0, exits = 0, portals = 0, chests = 0, enemies = 0
            for (index, spawn) in map.encounters {
                #expect(route[index] >= 0)
                #expect(map.canStand(at: map.center(index), radius: level.player.radius))
                switch spawn {
                case .boss(_, let room):
                    bosses += 1
                    rooms.insert(room)
                case .exit: exits += 1
                case .chest: chests += 1
                case .enemy: enemies += 1
                case .portal(let destination, let color):
                    portals += 1
                    #expect(destination != index)
                    #expect(map.encounters[destination] == .portal(destination: index, color: color))
                }
            }
            #expect(bosses == 1 && exits == 1)
            #expect(portals == 2 * content.portals.pairs)
            #expect(chests > 0 && enemies > 0)
        }
        #expect(rooms.count == content.bosses.count)
    }
}

@Test func playerArtwork() throws {
    let source = try GameJSON.player.data(bundle: .module)
    var player = try PlayerArtwork.read(source)
    #expect(player.colors["eyes"] != nil)
    player.colors["eyes"] = ["#ABC123"]
    player.crown = false
    #expect(try PlayerArtwork.read(player.data()) == player)
    player.colors["eyes"] = ["#ZZZZZZ"]
    #expect(throws: CocoaError.self) { try PlayerArtwork.read(player.data()) }
    player.colors.removeValue(forKey: "eyes")
    #expect(throws: CocoaError.self) { try PlayerArtwork.read(player.data()) }
}

extension DungeonTests {
    @Test func combatScalingAndPhases() throws {
        let content = try DungeonEncounters(bundle: .module)
        let enemy = try #require(content.enemies.types.first)
        #expect(enemy.scaled(forFloor: 1, isBoss: false) == enemy)
        let veteran = enemy.scaled(forFloor: 1000, isBoss: false)
        #expect(veteran.health == enemy.health * 2.5)
        #expect(veteran.speed == enemy.speed * 1.25)
        #expect(veteran.damage == enemy.damage + 2)
        for room in content.bosses {
            let boss = room.boss.scaled(forFloor: 1000, isBoss: true)
            #expect(boss.health == room.boss.health * 3)
            #expect(boss.speed == room.boss.speed * 1.2)
            let profile = try #require(boss.profile)
            #expect(profile.isValid)
            #expect(profile.phases.count >= 2)
            for (previous, next) in zip(profile.phases, profile.phases.dropFirst()) {
                let boundary = next.atOrBelowHealth
                #expect(profile.attacks(healthFraction: boundary.nextUp) == previous.attacks)
                #expect(profile.attacks(healthFraction: boundary) == next.attacks)
                #expect(previous.attacks != next.attacks)
            }
        }
    }

    @Test func attackGeometry() {
        let ring = BossHazard.ring(center: .zero, outer: 100, inner: 50)
        let beam = BossHazard.lane(origin: .zero, direction: .init(dx: 1, dy: 0), length: 140, halfWidth: 12)
        for shape in [ring, beam, .circle(center: .zero, radius: 45)] {
            for x in [-20, 1, 25, 70, 120, 150] {
                let p = CGPoint(x: x, y: 3)
                #expect(shape.contains(p) == shape.path.contains(p))
            }
        }
        #expect(!ring.contains(.zero))
        #expect(!beam.contains(CGPoint(x: -1, y: 0)))
    }

    @Test func pursuitAroundWall() throws {
        let data = try GameJSON.hellArena.data(bundle: .module)
        var object = try #require(JSONSerialization.jsonObject(with: data) as? [String: Any])
        object.removeValue(forKey: "generator")
        object["rooms"] = [["#####", "#@#.#", "#...#", "#####"]]
        let level = try JSONDecoder().decode(LevelDefinition.self, from: JSONSerialization.data(withJSONObject: object))
        let map = try Dungeon(level)
        let path = map.pursuitSteps(to: map.start)
        #expect(path[8] == 13)
        #expect(path[13] == 12)
        #expect(path[12] == 11)
        #expect(path[11] == map.start)
        #expect(path[7] == nil)
    }
}

@Test func campaignResources() throws {
    let campaign = try Campaign(bundle: .module)
    #expect(campaign.fighters.filter(\.isEnvoy).count == 1)
    #expect(campaign.fighters.compactMap(\.summon).count >= 2)
    #expect(campaign.pact.capacity == 12_000)
    let candidate = campaign.cards.first(where: \.blessable)
    let card = try #require(candidate)
    #expect(campaign.pact.blesses(card, roll: 0))
    #expect(!campaign.pact.blesses(card, roll: campaign.pact.blessingChance))
    #expect(!campaign.story.visit.isEmpty)
}

@Test func storyRoutes() throws {
    let campaign = try Campaign(bundle: .module)
    let arena = try GameJSON.hellArena.decode(LevelDefinition.self, bundle: .module)
    let hall = try GameJSON.ashHall.decode(LevelDefinition.self, bundle: .module)
    let safe = try Dungeon(hall)
    let sites = try #require(hall.doors)
    #expect(sites.count == 4)
    for point in sites.values {
        let destination = point[1] * safe.columns + point[0]
        #expect(safe.route(to: destination)[safe.start] != -1)
    }
    let content = try DungeonEncounters(bundle: .module)
    for chapter in campaign.story.chapters {
        for seed in 0..<8 {
            let map = try Dungeon(arena, seed: UInt64(seed), content: content, bossName: chapter.boss)
            let names = map.encounters.values.compactMap { spawn -> String? in
                if case .boss(let boss, _) = spawn { return boss.name }
                return nil
            }
            #expect(names == [chapter.boss])
        }
    }
}

@Test func layeredCharacterAndPortalArtwork() throws {
    let base = try PlayerArtwork.read(GameJSON.player.data(bundle: .module))
    let campaign = try Campaign(bundle: .module)
    for fighter in campaign.fighters {
        let artwork = fighter.appearance(base)
        #expect(artwork.layers.count == base.layers.count + fighter.layers.count)
        #expect(try PlayerArtwork.read(artwork.data()) == artwork)
    }
    let oldExport = """
    {"colors":{"ink":["#221122"],"cloth":["#221122"],"jacket":["#221122"],
    "skin":["#221122"],"eyes":["#221122"],"hair":["#221122"],
    "hairLight":["#221122"],"hairShadow":["#221122"]},
    "crown":false,"cape":true,"shoulder":false,
    "seal":[{"paint":"ink","points":[[-1,0],[0,1],[1,0]]}],
    "lowerBody":[{"paint":"ink","points":[[-10,420],[0,460],[10,420]]}],
    "torso":[{"seal":[2,160,4]}],
    "head":[{"paint":"ink","points":[[-20,60],[0,100],[20,60]]}]}
    """
    let migrated = try PlayerArtwork.studioArtwork(Data(oldExport.utf8), base: base)
    #expect(migrated.layers[1].points.first == CGPoint(x: 158, y: 160))
    #expect(migrated.cape && !migrated.crown)
    let portals = try DungeonEncounters(bundle: .module).portals
    #expect(portals.portal.layers.contains { $0.paint == "glow" })
    #expect(portals.exit.layers.contains { $0.paint == "glow" })
}
