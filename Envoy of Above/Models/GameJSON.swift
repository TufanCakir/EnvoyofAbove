//
//  GameJSON.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 17.12.26.
//

import Foundation

nonisolated enum GameJSON: String, CaseIterable, Sendable {

    // MARK: - Combat

    case attack
    case attacks
    case heavyAttack = "heavy-attack"
    case defense
    case dodge
    case magic

    // MARK: - Abilities

    case cards
    case ashHall = "ash_hall"

    // MARK: - Player

    case player
    case characters, story, tutorial, pact
    case health
    case energy
    case experience
    case inventory
    case coin

    // MARK: - Cards & Symbols

    case card
    case crown
    case sigil

    // MARK: - Controls

    case joystickBase = "joystick-base"
    case joystickKnob = "joystick-knob"
    case interact

    // MARK: - Interface

    case close
    case pause
    case settings
    case engine
    case appearance
    case soundtrack
    case artwork
    case iconStudio = "icon-studio"
    case materialLab = "material-lab"
    case intelligence
    case chevronRight = "chevron-right"
    case chevronLeft = "chevron-left"
    case confirm

    // MARK: - World

    case hellArena = "hell_arena"
    case enemies, chests, portals
    case bossRooms = "boss_rooms"

    // MARK: - Audio

    case music

    // MARK: - Resource

    var filename: String {
        rawValue + ".json"
    }

    func url(bundle: Bundle = .main) throws -> URL {
        guard
            let url = bundle.url(
                forResource: rawValue,
                withExtension: "json"
            )
        else {
            throw ResourceError.missing(filename)
        }

        return url
    }

    // MARK: - Data

    func data(bundle: Bundle = .main) throws -> Data {
        let resourceURL = try url(bundle: bundle)

        do {
            return try Data(contentsOf: resourceURL)
        } catch {
            throw ResourceError.unreadable(filename, error)
        }
    }

    // MARK: - Decoding

    func decode<Value: Decodable>(
        _ type: Value.Type,
        bundle: Bundle = .main
    ) throws -> Value {

        let resourceData = try data(bundle: bundle)

        do {
            return try JSONDecoder().decode(
                type,
                from: resourceData
            )
        } catch {
            throw ResourceError.invalid(filename, error)
        }
    }

    static func loadCards(bundle: Bundle = .main) throws -> [CardDefinition] {
        let deck = try cards.decode([CardDefinition].self, bundle: bundle)
        guard !deck.isEmpty, Set(deck.map(\.id)).count == deck.count,
            deck.allSatisfy({ card in
                card.version == 1 && !card.id.isEmpty && !card.name.isEmpty
                    && card.effect.value > 0 && card.effect.duration >= 0
                    && card.cost.hellfireWounds == 1
            })
        else {
            throw ResourceError.invalid(
                cards.filename,
                CocoaError(.fileReadCorruptFile)
            )
        }
        return deck
    }

    // MARK: - Availability

    func exists(bundle: Bundle = .main) -> Bool {
        bundle.url(
            forResource: rawValue,
            withExtension: "json"
        ) != nil
    }

    static func missingResources(
        bundle: Bundle = .main
    ) -> [GameJSON] {
        allCases.filter { !$0.exists(bundle: bundle) }
    }

    // MARK: - Errors

    enum ResourceError: LocalizedError {

        case missing(String)
        case unreadable(String, Error)
        case invalid(String, Error)

        var errorDescription: String? {
            switch self {

            case .missing(let filename):
                "Die Datei \(filename) fehlt."

            case .unreadable(let filename, let error):
                """
                Die Datei \(filename) konnte nicht gelesen werden.
                \(error.localizedDescription)
                """

            case .invalid(let filename, let error):
                """
                Ungültige JSON-Daten in \(filename).
                \(String(describing: error))
                """
            }
        }
    }
}
