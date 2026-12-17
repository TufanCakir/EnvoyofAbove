//
//  LevelDefinition.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 17.12.26.
//

import CoreGraphics
import Foundation

nonisolated struct LevelDefinition: Decodable, Identifiable {
    let version: Int
    let id, name: String
    let tileSize, wallHeight: CGFloat
    let rooms: [[String]]
    let generator: Generator?
    let doors: [String: [Int]]?
    let palettes: [Palette]
    let player: LevelPlayer
    let camera: LevelCamera

    struct Generator: Decodable {
        let columns, rows, corridorLength, corridorWidth: Int
        let loopChance: Double
        let seed: UInt64?
    }

    struct Palette: Decodable {
        let voidColor, floor, wall, edge, glow: String
    }

    func validate(bosses: [DungeonEncounters.BossRoom] = []) throws {
        let invalid = CocoaError(.fileReadCorruptFile)
        guard version == 2, !id.isEmpty, !name.isEmpty,
            (32...512).contains(tileSize), (0...tileSize).contains(wallHeight),
            player.width > 0, player.height > 0, player.radius > 0,
            player.radius < tileSize / 2,
            (0...5000).contains(player.movementSpeed),
            (0.25...4).contains(camera.scale), camera.followSpeed > 0,
            !palettes.isEmpty, let first = rooms.first, let line = first.first
        else { throw invalid }
        for palette in palettes {
            for color in [
                palette.voidColor, palette.floor, palette.wall, palette.edge,
                palette.glow,
            ] {
                guard color.count == 7, color.first == "#",
                    color.dropFirst().allSatisfy(\.isHexDigit)
                else { throw invalid }
            }
        }

        let w = line.utf8.count
        let h = first.count
        if let doors {
            guard generator == nil,
                Set(doors.keys) == ["parents", "prince", "well", "returnGate"],
                Set(doors.values).count == 4,
                doors.values.allSatisfy({ point in
                    point.count == 2 && first.indices.contains(point[1])
                        && Array(first[point[1]].utf8).indices.contains(
                            point[0]
                        )
                        && Array(first[point[1]].utf8)[point[0]]
                            == UInt8(ascii: ".")
                })
            else { throw invalid }
        }
        guard (3...1024).contains(w), (3...1024).contains(h) else {
            throw invalid
        }
        if let g = generator {
            guard rooms.count >= 2, (1...128).contains(g.columns),
                (1...128).contains(g.rows),
                (0...64).contains(g.corridorLength),
                (1...min(w, h) - 2).contains(g.corridorWidth),
                (0...1).contains(g.loopChance),
                (w + g.corridorLength) * (h + g.corridorLength) * g.columns
                    * g.rows <= 1_048_576
            else { throw invalid }
        } else if rooms.count != 1 {
            throw invalid
        }

        let layouts = try bosses.map { boss in
            let symbols = boss.map.joined()
            guard !boss.name.isEmpty, symbols.filter({ $0 == "B" }).count == 1,
                symbols.filter({ $0 == "X" }).count == 1
            else { throw invalid }
            return boss.map.map {
                $0.replacingOccurrences(of: "B", with: ".")
                    .replacingOccurrences(of: "X", with: ".")
            }
        }
        for (index, room) in (rooms + layouts).enumerated() {
            guard room.count == h, room.allSatisfy({ $0.utf8.count == w })
            else { throw invalid }
            let cells = room.flatMap { $0.utf8 }
            guard
                cells.filter({ $0 == Dungeon.spawn }).count
                    == (index == 0 ? 1 : 0),
                cells.allSatisfy({ "#.@P~*".utf8.contains($0) })
            else { throw invalid }
            var open = Set(cells.indices.filter { Dungeon.walkable(cells[$0]) })
            for i in cells.indices {
                let x = i % w
                let y = i / w
                if x == 0 || y == 0 || x == w - 1 || y == h - 1 {
                    guard cells[i] == Dungeon.wall else { throw invalid }
                }
            }
            // Every possible doorway must meet connected floor inside its room.
            if let g = generator {
                for n in 0..<g.corridorWidth {
                    let x = (w - g.corridorWidth) / 2 + n
                    let y = (h - g.corridorWidth) / 2 + n
                    guard open.contains(w + x), open.contains((h - 2) * w + x),
                        open.contains(y * w + 1), open.contains(y * w + w - 2)
                    else { throw invalid }
                }
            }
            guard let start = open.popFirst() else { throw invalid }
            var stack = [start]
            while let i = stack.popLast() {
                for next in [i - 1, i + 1, i - w, i + w]
                where open.remove(next) != nil {
                    stack.append(next)
                }
            }
            guard open.isEmpty else { throw invalid }
        }
    }
}

nonisolated struct LevelPlayer: Decodable {
    let width, height, movementSpeed, radius: CGFloat
    let idleAnimation: Bool
}

nonisolated struct LevelCamera: Decodable {
    let scale, offsetX, offsetY, followSpeed: CGFloat
}

// ASCII rows run down from the top. SpriteKit's positive Y axis points up.
nonisolated struct Dungeon {
    static let wall = UInt8(ascii: "#")
    static let spawn = UInt8(ascii: "@")
    static let floorTile = UInt8(ascii: ".")
    static func walkable(_ tile: UInt8) -> Bool {
        tile == floorTile || tile == spawn || tile == UInt8(ascii: "*")
    }

    let columns, rows: Int
    let tileSize: CGFloat
    let cells: [UInt8]
    let start: Int
    let palette: LevelDefinition.Palette
    let seed: UInt64

    let encounters: [Int: DungeonEncounters.Spawn]

    init(
        _ level: LevelDefinition,
        seed override: UInt64? = nil,
        content: DungeonEncounters? = nil,
        bossName: String? = nil
    ) throws {
        try level.validate(bosses: content?.bosses ?? [])
        let g = level.generator
        let seed = override ?? g?.seed ?? UInt64.random(in: .min ... .max)
        self.seed = seed
        var random = SeededRandom(state: seed)
        palette =
            level.palettes[
                Int.random(in: level.palettes.indices, using: &random)
            ]
        tileSize = level.tileSize
        let rooms = level.rooms.map { room in room.flatMap { $0.utf8 } }
        let h = level.rooms[0].count
        let w = rooms[0].count / h
        let nx = g?.columns ?? 1
        let ny = g?.rows ?? 1
        let gap = g?.corridorLength ?? 0
        let width = nx * (w + gap) - gap
        columns = width
        rows = ny * (h + gap) - gap
        var map = Array(repeating: Self.wall, count: width * rows)
        func origin(_ room: Int) -> Int {
            (room / nx) * (h + gap) * width + (room % nx) * (w + gap)
        }
        var placements: [Int: DungeonEncounters.Spawn] = [:]
        var portalSites: [Int] = []
        let distant = (1..<(nx * ny)).filter {
            $0 % nx + $0 / nx >= (nx + ny - 1) / 2
        }
        let bossIndex = distant.randomElement(using: &random)
        let boss = content?.bosses.filter {
            bossName == nil || $0.boss.name == bossName
        }
        .randomElement(using: &random)
        if bossName != nil && (boss == nil || bossIndex == nil) {
            throw CocoaError(.fileReadCorruptFile)
        }
        for i in 0..<(nx * ny) {
            var template =
                i == 0
                ? rooms[0]
                : rooms[Int.random(in: 1..<rooms.count, using: &random)]
            func cell(_ j: Int) -> Int { origin(i) + (j / w) * width + j % w }
            if i == bossIndex, let boss, let content {
                template = boss.map.flatMap { $0.utf8 }
                for j in template.indices {
                    switch template[j] {
                    case UInt8(ascii: "B"):
                        placements[cell(j)] = .boss(boss.boss, room: boss.name)
                    case UInt8(ascii: "X"):
                        placements[cell(j)] = .exit(
                            color: content.portals.exitColor
                        )
                    default: continue
                    }
                    template[j] = Self.floorTile
                }
            } else if let content {
                var sites = template.indices.filter {
                    template[$0] == Self.floorTile
                }
                sites.shuffle(using: &random)
                if i == 0 {
                    sites.removeAll { j in
                        abs(j % w - w / 2) + abs(j / w - h / 2) != 2
                    }
                }
                if i == 0
                    || Double.random(in: 0..<1, using: &random)
                        < content.chests.chance,
                    let j = sites.popLast(),
                    let chest = content.chests.types.randomElement(
                        using: &random
                    )
                {
                    placements[cell(j)] = .chest(chest)
                }
                if let j = sites.popLast() { portalSites.append(cell(j)) }
                if i != 0,
                    Double.random(in: 0..<1, using: &random)
                        < content.enemies.chance
                {
                    let count = Int.random(
                        in: 1...content.enemies.maxPerRoom,
                        using: &random
                    )
                    for j in sites.prefix(count) {
                        if let enemy = content.enemies.types.randomElement(
                            using: &random
                        ) {
                            placements[cell(j)] = .enemy(enemy)
                        }
                    }
                }
            }
            let offset = origin(i)
            for y in 0..<h {
                let row = offset + y * width
                map.replaceSubrange(
                    row..<(row + w),
                    with: template[(y * w)..<((y + 1) * w)]
                )
            }
        }

        if let content {
            // Pair different rooms, keeping a shortcut near the entrance.
            let pairs = min(content.portals.pairs, portalSites.count / 2)
            for i in 0..<pairs {
                let a = portalSites[i]
                let other = Int.random(
                    in: max(pairs, portalSites.count / 2)..<portalSites.count,
                    using: &random
                )
                let b = portalSites.remove(at: other)
                let color = content.portals.colors[
                    i % content.portals.colors.count
                ]
                placements[a] = .portal(destination: b, color: color)
                placements[b] = .portal(destination: a, color: color)
            }
        }
        encounters = placements

        if let g {
            // A randomized spanning tree guarantees access to all rooms. Extra doors form loops.
            var edges: [(from: Int, to: Int, horizontal: Bool)] = []
            for i in 0..<(nx * ny) {
                if i % nx + 1 < nx { edges.append((i, i + 1, true)) }
                if i + nx < nx * ny { edges.append((i, i + nx, false)) }
            }
            edges.shuffle(using: &random)
            var parent = Array(0..<(nx * ny))
            func root(_ i: Int) -> Int {
                var j = i
                while parent[j] != j {
                    parent[j] = parent[parent[j]]
                    j = parent[j]
                }
                return j
            }
            for edge in edges {
                let a = root(edge.from)
                let b = root(edge.to)
                if a == b
                    && Double.random(in: 0..<1, using: &random) >= g.loopChance
                {
                    continue
                }
                parent[a] = b
                let base = origin(edge.from)
                for n in 0..<g.corridorWidth {
                    let x = (w - g.corridorWidth) / 2 + n
                    let y = (h - g.corridorWidth) / 2 + n
                    let first =
                        edge.horizontal
                        ? y * width + w - 1 : (h - 1) * width + x
                    for step in 0..<(gap + 2) {
                        map[
                            base + first + step * (edge.horizontal ? 1 : width)
                        ] = Self.floorTile
                    }
                }
            }
        }
        guard let spawn = map.firstIndex(of: Self.spawn) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        start = spawn
        cells = map
    }

    // Reverse breadth-first search gives every reachable tile its next step.
    func route(to target: Int) -> [Int] {
        var next = Array(repeating: -1, count: cells.count)
        next[target] = target
        var queue = [target]
        var cursor = 0
        while cursor < queue.count {
            let i = queue[cursor]
            cursor += 1
            for j in [i - 1, i + 1, i - columns, i + columns]
            where next[j] == -1 && Self.walkable(cells[j]) {
                next[j] = i
                queue.append(j)
            }
        }
        return next
    }

    // One local distance field for the whole pack, rebuilt only on a tile change.
    func pursuitSteps(to target: Int) -> [Int: Int] {
        var next = [target: target]
        var frontier = [target]
        for _ in 0..<8 {
            var following: [Int] = []
            for i in frontier {
                for j in [i - 1, i + 1, i - columns, i + columns]
                where next[j] == nil && Self.walkable(cells[j]) {
                    next[j] = i
                    following.append(j)
                }
            }
            frontier = following
        }
        return next
    }

    func center(_ index: Int) -> CGPoint {
        CGPoint(
            x: (CGFloat(index % columns) + 0.5) * tileSize,
            y: -(CGFloat(index / columns) + 0.5) * tileSize
        )
    }

    func canStand(at point: CGPoint, radius: CGFloat) -> Bool {
        let left = Int(floor((point.x - radius) / tileSize))
        let right = Int(floor((point.x + radius) / tileSize))
        let top = Int(floor((-point.y - radius) / tileSize))
        let bottom = Int(floor((-point.y + radius) / tileSize))
        guard left >= 0, right < columns, top >= 0, bottom < rows else {
            return false
        }
        for y in top...bottom {
            for x in left...right where !Self.walkable(cells[y * columns + x]) {
                return false
            }
        }
        return true
    }

    private struct SeededRandom: RandomNumberGenerator {
        var state: UInt64
        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var z = state
            z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
            z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
            return z ^ (z >> 31)
        }
    }
}
