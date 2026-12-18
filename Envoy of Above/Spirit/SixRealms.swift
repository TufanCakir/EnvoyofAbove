//
//  SixRealms.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 18.12.26.
//

import Foundation

nonisolated struct SixRealms {
    struct Realm: Codable, Identifiable {
        let id, name, ruler, site, danger, material: String
    }

    struct Patron: Codable, Identifiable {
        let id, name, realm, line: String
    }

    struct Entry: Codable, Identifiable {
        enum Category: String, Codable, CaseIterable {
            case deity, spirit, realm, court, seal, artifact, legend
        }
        enum Origin: String, Codable {
            case tradition, religion, literature, fiction
        }
        let id, name, englishName, body, englishBody, ref: String
        let category: Category
        let origin: Origin
    }

    struct File<Row: Codable>: Codable {
        let version: Int
        let items: [Row]
    }

    static func read<Row: Codable & Identifiable>(_ name: String) throws
        -> [Row] where Row.ID == String
    {
        #if SWIFT_PACKAGE
            let bundle = Bundle.module
        #else
            let bundle = Bundle.main
        #endif
        guard let url = bundle.url(forResource: name, withExtension: "json")
        else {
            throw CocoaError(.fileNoSuchFile)
        }
        let file = try JSONDecoder().decode(
            File<Row>.self,
            from: Data(contentsOf: url)
        )
        let ids = Set(file.items.map(\.id))
        guard file.version == 1, !ids.isEmpty, !ids.contains(""),
            ids.count == file.items.count
        else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return file.items
    }

    let realms: [Realm]
    let patrons: [Patron]
    let codex: [Entry]
    static let bundled = Result { try SixRealms() }

    init() throws {
        realms = try Self.read("realms")
        patrons = try Self.read("deities")
        codex = try Self.read("codex")
        let worlds = Set(realms.map(\.id))
        let names = Set(patrons.map(\.id))
        guard realms.count == 6, patrons.count == 12,
            realms.allSatisfy({ names.contains($0.ruler) }),
            patrons.allSatisfy({ worlds.contains($0.realm) })
        else { throw CocoaError(.fileReadCorruptFile) }
    }
}
