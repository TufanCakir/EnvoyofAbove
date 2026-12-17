import Foundation
import Testing
@testable import EnvoyAudioCore

struct SignalTests {
    @Test func resources() throws {
        #expect(GameJSON.missingResources(bundle: .module).isEmpty)
        let level = try GameJSON.hellArena.decode(LevelDefinition.self, bundle: .module)
        try level.validate()
        let cards = try GameJSON.loadCards(bundle: .module)
        #expect(Set(cards.map(\.id)).count == 3)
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
