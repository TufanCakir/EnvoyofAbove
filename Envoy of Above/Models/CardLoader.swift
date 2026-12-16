//
//  CardLoader.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import Foundation

nonisolated enum CardLoader {

    enum CardError: LocalizedError {

        case fileNotFound(String)
        case invalidCard(String)

        var errorDescription: String? {

            switch self {

            case .fileNotFound(let name):
                "Card file not found: \(name)"

            case .invalidCard(let id):
                "Invalid card definition: \(id)"
            }
        }
    }

    static func load(
        _ name: String,
        bundle: Bundle = .main
    ) throws -> CardDefinition {

        let url =
            bundle.url(
                forResource: name,
                withExtension: "json",
                subdirectory: "Cards"
            )
            ?? bundle.url(
                forResource: name,
                withExtension: "json"
            )

        guard let url else {
            throw CardError.fileNotFound(name)
        }

        let data = try Data(contentsOf: url)

        let card = try JSONDecoder().decode(
            CardDefinition.self,
            from: data
        )

        guard card.version == 1,
            !card.id.isEmpty,
            !card.name.isEmpty,
            card.effect.value.isFinite,
            card.effect.value >= 0,
            card.effect.duration.isFinite,
            card.effect.duration >= 0,
            card.cost.hellfireWounds >= 0
        else {

            throw CardError.invalidCard(card.id)
        }

        return card
    }

    static func loadAll(
        bundle: Bundle = .main
    ) throws -> [CardDefinition] {

        let urls =
            bundle.urls(
                forResourcesWithExtension: "json",
                subdirectory: "Cards"
            ) ?? []

        return try urls.map { url in

            try load(
                url.deletingPathExtension().lastPathComponent,
                bundle: bundle
            )
        }
        .sorted { $0.id < $1.id }
    }
}
