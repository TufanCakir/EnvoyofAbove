//
//  DungeonEncounters.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 17.12.26.
//

import Foundation

nonisolated struct DungeonEncounters {
    struct Enemy: Decodable, Equatable {
        let name, color: String
        let health, damage, speed, range, cooldown: Double

        enum Form: Int, Decodable { case guardian, blade, king }
        var form: Form? = nil
        var profile: BossProfile? = nil

        func scaled(forFloor floor: Int, isBoss: Bool) -> Self {
            let step = Double(max(1, min(floor, 100)) - 1)
            let healthMultiplier =
                isBoss
                ? min(3.0, 1 + step * 0.09)
                : min(2.5, 1 + step * 0.06)
            let speedMultiplier =
                isBoss
                ? min(1.20, 1 + step * 0.01)
                : min(1.25, 1 + step * 0.015)
            let damageBonus = min(2, Int(step) / 10)

            return Self(
                name: name,
                color: color,
                health: health * healthMultiplier,
                damage: damage + Double(damageBonus),
                speed: speed * speedMultiplier,
                range: range,
                cooldown: cooldown,
                form: form,
                profile: profile
            )
        }
    }

    struct Chest: Decodable, Equatable {
        let name, color: String
        let coins, sigils, food, water: Int
    }

    struct BossRoom: Decodable {
        let name: String
        let boss: Enemy
        let map: [String]
    }

    struct Portals: Decodable {
        let pairs: Int
        let colors: [String]
        let exitColor: String
        let interactionDistance: Double
    }

    struct Enemies: Decodable {
        let chance: Double
        let maxPerRoom: Int
        let types: [Enemy]
    }

    struct Chests: Decodable {
        let chance: Double
        let types: [Chest]
    }

    enum Spawn: Equatable {
        case enemy(Enemy)
        case boss(Enemy, room: String)
        case chest(Chest)
        case portal(destination: Int, color: String)
        case exit(color: String)
    }

    let enemies: Enemies
    let chests: Chests
    let bosses: [BossRoom]
    let portals: Portals

    init(bundle: Bundle = .main) throws {
        enemies = try GameJSON.enemies.decode(Enemies.self, bundle: bundle)
        chests = try GameJSON.chests.decode(Chests.self, bundle: bundle)
        bosses = try GameJSON.bossRooms.decode([BossRoom].self, bundle: bundle)
        portals = try GameJSON.portals.decode(Portals.self, bundle: bundle)

        func valid(_ color: String) -> Bool {
            color.count == 7 && color.first == "#"
                && color.dropFirst().allSatisfy(\.isHexDigit)
        }
        guard !enemies.types.isEmpty, !chests.types.isEmpty, !bosses.isEmpty,
            (0...1).contains(enemies.chance), (0...1).contains(chests.chance),
            (1...12).contains(enemies.maxPerRoom),
            (0...64).contains(portals.pairs),
            (0.5...3).contains(portals.interactionDistance),
            valid(portals.exitColor),
            !portals.colors.isEmpty, portals.colors.allSatisfy(valid),
            chests.types.allSatisfy({
                valid($0.color) && !$0.name.isEmpty && (0...9).contains($0.food)
                    && (0...9).contains($0.water)
                    && (0...1_000_000).contains($0.coins)
                    && (0...1_000_000).contains($0.sigils)
            }),
            (enemies.types + bosses.map(\.boss)).allSatisfy({
                valid($0.color) && !$0.name.isEmpty
                    && ($0.profile?.isValid ?? true) && $0.health > 0
                    && $0.damage >= 0 && (1...500).contains($0.speed)
                    && (1...500).contains($0.range)
                    && (0.2...60).contains($0.cooldown)
            })
        else { throw CocoaError(.fileReadCorruptFile) }
    }
}
