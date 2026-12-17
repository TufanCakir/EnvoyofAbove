//
//  PlayerStatusTool.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import Foundation
import FoundationModels

@available(iOS 26.0, *)
struct PlayerStatusTool: Tool {
    let name = "getPlayerStatus"
    let description = """
        Liefert den gespeicherten Stand des Boten mit Kartenbestand, allen Siegeln und ihren \
        Effekten, Pakt, Versorgung, Wunden, Fortschritt und Charakterwerten. Auch für Rückfragen \
        zu einer einzelnen Karte oder Empfehlungen verwenden.
        """
    let playerProvider: @MainActor @Sendable () -> PlayerStatus

    @Generable
    struct Arguments {}

    func call(arguments: Arguments) async throws -> String {
        try Task.checkCancellation()
        let player = await playerProvider()
        guard let campaign = try? Campaign.bundled.get() else {
            return
                "Spielstand und Kartenbibliothek sind derzeit nicht verfügbar."
        }
        let journey = player.journey
        let chapter = campaign.story.chapters.dropFirst(
            max(0, journey.completed)
        ).first
        return """
            Gespeicherter Bote \(player.title), Stufe \(player.level), XP \(player.xp)/\(player.maxXP).
            Kapitel: \(chapter?.title ?? "Kampagne abgeschlossen"). Halle der Asche: \(journey.inHell).
            Lebenspunkte \(player.health)/\(player.maxHealth), Energie \(player.energy)/\(player.maxEnergy).
            Schaden \(player.damage), Verteidigung \(player.defense), kritische Chance \(player.criticalChance) %, kritischer Schaden \(player.criticalDamage) %.
            Gespeicherte Coins \(player.coins), Sigil \(player.sigil). Keine Live-Daten aus laufenden Kämpfen.
            Wunden \(player.hellfireWounds), Hunger \(player.hunger)/100, Durst \(player.thirst)/100.
            Essen \(journey.food), Wasser \(journey.water). Bei Hunger erst essen, dann je Wunde ein Wasser.
            \(Self.inventory(player, campaign: campaign))
            """
    }

    nonisolated static func inventory(
        _ player: PlayerStatus,
        campaign: Campaign
    ) -> String {
        let pact = campaign.pact
        let cards = campaign.cards.filter(\.consumable)
        let effects = cards.map { "• " + cardDetails($0) }.joined(
            separator: "\n"
        )
        let availability =
            player.availableCards == 0
            ? "Das Kästchen ist leer. Keine Karte ist mehr verfügbar."
            : player.journey.inHell || !player.canConsumeCard
                ? "Der Vorrat bleibt erhalten. Derzeit ist keine Karte einsetzbar."
                : "Im Kampf kannst du jedes dieser Siegel wählen."
        return """
            \(player.availableCards) von \(pact.capacity) Karten übrig. \(player.usedCards) verbraucht, davon \(player.blessedCards) gesegnet.
            \(availability)
            \(cards.count) Siegeltypen teilen sich einen Vorrat. Es gibt keine Stückzahl pro Typ.
            Jede Anwendung kostet eine Karte und eine Höllenfeuerwunde. Segnung erst beim Schlucken mit \(pact.blessingChance.formatted(.percent)) Chance.
            \(effects)
            """
    }

    nonisolated static func cardDetails(_ card: CardDefinition) -> String {
        let effect = card.effect
        let value = effect.value.formatted()
        let action =
            switch effect.type {
            case .damageMultiplier: "Schaden ×\(value)"
            case .defenseMultiplier: "Verteidigung ×\(value)"
            case .heal: "heilt bis zu \(value) Lebenspunkte"
            case .restoreEnergy: "stellt bis zu \(value) Energie wieder her"
            case .movementSpeedMultiplier: "Lauftempo ×\(value)"
            case .invulnerability: "schützt vor gegnerischen Treffern"
            case .drain:
                "heilt dich um \(effect.value.formatted(.percent)) des zugefügten Schadens"
            case .freeze: "hält Gegner und ihre Angriffe an"
            case .nova:
                "\(value) Schaden an sichtbaren Gegnern im Umkreis von drei Feldern"
            }
        let duration =
            effect.duration > 0
            ? " für \(effect.duration.formatted()) Sekunden" : ", sofort"
        return "\(card.name) – \(action)\(duration)."
    }

    nonisolated static func cardAnswer(
        _ input: String,
        player: PlayerStatus,
        campaign: Campaign
    ) -> String? {
        let words = input.lowercased().split { !$0.isLetter }.map(String.init)
        let phrases = [
            "welche karten habe", "welche karten hab ", "welche karten besitz",
            "was für karten habe", "welche siegel habe", "welche siegel besitz",
            "zeig mir meine karten", "liste meine karten",
            "meine karten anzeigen",
        ]
        let text = words.joined(separator: " ")
        if text == "meine karten" || text == "welche karten"
            || phrases.contains(where: { text.contains($0) })
        {
            return
                "Bote, dein Kästchen enthält \(inventory(player, campaign: campaign))"
        }
        let matches = campaign.cards.filter {
            text.contains($0.name.lowercased())
        }
        if matches.count == 1, let card = matches.first,
            [
                "was macht", "was tut", "was kann", "was ist", "wie wirkt",
                "erklär", "welchen effekt",
            ]
            .contains(where: { text.contains($0) })
                || text == card.name.lowercased()
        {
            let usable =
                player.canConsumeCard && !player.journey.inHell
                && card.consumable
            return cardDetails(card)
                + (usable
                    ? " Beim Schlucken verbrauchst du eine Karte und erhältst eine Höllenfeuerwunde."
                    : " Dieses Siegel kannst du gerade nicht einsetzen.")
        }
        return nil
    }

    nonisolated static func needsStatus(_ input: String) -> Bool {
        let text = input.lowercased()
        let terms = [
            "kart", "siegel", "kästchen", "inventar", "vorrat", "segen",
            "gesegnet",
            "wund", "hung", "durst", "wasser", "essen", "energie", "leben",
            "status",
            "stufe", "level", "xp", "sigil", "coin", "münz", "kapitel",
            "besitz", "übrig",
            "wie viel", "bereit", "schaden", "heil", "pakt", "card",
        ]
        if terms.contains(where: { text.contains($0) }) { return true }
        return
            (try? Campaign.bundled.get().cards.contains {
                text.contains($0.name.lowercased())
            }) == true
    }
}

@available(iOS 27.0, *)
nonisolated extension SessionPropertyValues {
    @SessionPropertyEntry var envoyDidCall: Bool = false
}

@available(iOS 27.0, *)
struct YarmaProfile: LanguageModelSession.DynamicProfile {
    let tool: PlayerStatusTool
    let instructions: String
    let needsStatus: Bool
    @SessionProperty(\.envoyDidCall) var didCall

    var body: some LanguageModelSession.DynamicProfile {
        Profile {
            Instructions { instructions }
            tool
        }
        .toolCallingMode(
            didCall ? .disallowed : needsStatus ? .required : .allowed
        )
        .onToolCall { didCall = true }
    }
}
