//
//  Campaign.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 17.12.26.
//

import Foundation

nonisolated struct Fighter: Decodable, Identifiable {
    let id, name, role, bio, power: String
    let speed, damage: Double
    let cape, shoulder: Bool
    let size: CGSize
    let layers: [PlayerArtwork.Layer]
    let colors: ArtworkColors
    let summon: Summon?

    struct Summon: Decodable {
        let type: CardEffectType
        let value, duration, cooldown: Double
    }

    var isEnvoy: Bool { id == "envoy" }

    func appearance(_ base: PlayerArtwork) -> PlayerArtwork {
        var result = base
        result.crown = false
        result.cape = cape
        result.shoulder = shoulder
        result.colors.merge(colors.stops) { _, fighter in fighter }
        result.layers += layers.map { $0.scaled(from: size, to: base.size) }
        return result
    }
}

nonisolated struct PactRules: Decodable {
    let capacity: Int
    let blessingChance, blessingMultiplier, graceSeconds, damagePerWound,
        tickSeconds: Double

    func blesses(_ card: CardDefinition, roll: Double) -> Bool {
        card.blessable && roll < blessingChance
    }
}

nonisolated struct DialogueLine: Decodable {
    let speaker, text: String
    let closing: Bool?
}

nonisolated struct Campaign {
    struct Chapter: Decodable {
        let title, boss: String
        let intro, outro: [DialogueLine]
    }

    struct Story: Decodable {
        let chapters: [Chapter]
        let audience: [DialogueLine]
        let prologue, law, door, visit, death, ending: [DialogueLine]
    }

    let fighters: [Fighter]
    let pact: PactRules
    let story: Story
    let tutorial: [DialogueLine]
    let cards: [CardDefinition]

    static let bundled = Result { try Campaign() }

    init(bundle: Bundle = .main) throws {
        fighters = try GameJSON.characters.decode(
            [Fighter].self,
            bundle: bundle
        )
        story = try GameJSON.story.decode(Story.self, bundle: bundle)
        tutorial = try GameJSON.tutorial.decode(
            [DialogueLine].self,
            bundle: bundle
        )
        pact = try GameJSON.pact.decode(PactRules.self, bundle: bundle)
        cards = try GameJSON.loadCards(bundle: bundle)
        let base = try PlayerArtwork.read(GameJSON.player.data(bundle: bundle))
        let invalid = CocoaError(.fileReadCorruptFile)
        let encounters = try DungeonEncounters(bundle: bundle)
        guard !story.chapters.isEmpty, !story.audience.isEmpty,
            story.chapters.allSatisfy({ chapter in
                !chapter.title.isEmpty && !chapter.intro.isEmpty
                    && !chapter.outro.isEmpty
                    && encounters.bosses.contains {
                        $0.boss.name == chapter.boss
                    }
            }), fighters.first?.isEnvoy == true,
            Set(fighters.map(\.id)).count == fighters.count,
            (1...1_000_000).contains(pact.capacity),
            (0...1).contains(pact.blessingChance),
            (1...10).contains(pact.blessingMultiplier), pact.graceSeconds > 0,
            pact.damagePerWound > 0, pact.tickSeconds >= 0.5,
            [
                tutorial, story.prologue, story.law, story.door, story.visit,
                story.death, story.ending,
            ]
            .allSatisfy({
                !$0.isEmpty
                    && $0.allSatisfy { !$0.speaker.isEmpty && !$0.text.isEmpty }
            })
        else { throw invalid }
        for fighter in fighters {
            guard !fighter.name.isEmpty, !fighter.id.isEmpty,
                (1...2048).contains(fighter.size.width),
                (1...2048).contains(fighter.size.height),
                fighter.isEnvoy == (fighter.summon == nil),
                (0.25...3).contains(fighter.speed),
                (0.25...3).contains(fighter.damage)
            else { throw invalid }
            if let skill = fighter.summon {
                guard skill.value > 0, skill.duration > 0,
                    skill.cooldown >= skill.duration
                else { throw invalid }
            }
            _ = try PlayerArtwork.read(fighter.appearance(base).data())
        }
    }
}
