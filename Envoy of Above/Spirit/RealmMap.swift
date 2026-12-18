//
//  RealmMap.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 18.12.26.
//

import Foundation

#if SWIFT_PACKAGE
    @testable import EnvoyAudioCore
#endif

nonisolated struct RealmMap: Codable, Identifiable {
    let id: String
    let chest, passage, landing, hazard: [Int]
    let keyPhase: String
    let rows, palette: [String]
    let shrine, trail, secret, guardian, gate, escort: [Int]

    func index(_ point: [Int]) -> Int {
        point[1] * (rows.first?.utf8.count ?? 0) + point[0]
    }

    func definition(name: String) throws -> LevelDefinition {
        let sites = [
            shrine, trail, secret, guardian, gate, escort, chest, passage,
            landing, hazard,
        ]
        guard palette.count == 4, Set(sites).count == sites.count,
            sites.allSatisfy({ point in
                point.count == 2 && rows.indices.contains(point[1])
                    && Array(rows[point[1]].utf8).indices.contains(point[0])
                    && Array(rows[point[1]].utf8)[point[0]] == Dungeon.floorTile
            })
        else { throw CocoaError(.fileReadCorruptFile) }
        let level = LevelDefinition(
            version: 2,
            id: id,
            name: name,
            tileSize: 104,
            wallHeight: 40,
            rooms: [rows],
            generator: nil,
            doors: nil,
            palettes: [
                .init(
                    voidColor: "#08090C",
                    floor: palette[0],
                    wall: palette[1],
                    edge: palette[2],
                    glow: palette[3]
                )
            ],
            player: .init(
                width: 96,
                height: 150,
                movementSpeed: 300,
                radius: 22,
                idleAnimation: true
            ),
            camera: .init(scale: 1.65, offsetX: 0, offsetY: 44, followSpeed: 8)
        )
        try level.validate()
        return level
    }
}
