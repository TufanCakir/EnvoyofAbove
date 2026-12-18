//
//  CombatButton.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 18.12.26.
//

import Foundation
import FoundationModels

@available(iOS 26.0, *)
struct SpiritLedgerTool: Tool {
    let name = "spiritLedger"
    let description =
        "Liest Auftrag, Ressourcen, Verträge, Beziehungen, Talismane und Karma."
    let snapshot: String

    @Generable
    struct Arguments {}

    func call(arguments: Arguments) async throws -> String {
        try Task.checkCancellation()
        return snapshot
    }
}

enum SpiritOracle {
    static func speak(_ state: SpiritJourney, stage: SpiritTrials.Stage) async
        -> String
    {
        let patron = stage.patron
        let trust = state.trust[patron.id, default: 0]
        let kin = try? SpiritTrials.bundled.get().archive.people.first {
            $0.id == patron.id
        }?.kin
        let key: String
        if trust < 0 {
            key = "rival"
        } else if state.contract == patron.id {
            key = "pact"
        } else if let kin, state.trust[kin, default: 0] >= 3 {
            key = "kin"
        } else if !state.bound.isEmpty {
            key = "sealed"
        } else if state.history["free", default: 0] > 0 {
            key = "freed"
        } else if state.points >= 60 {
            key = "cultivated"
        } else if trust >= 3 {
            key = "ally"
        } else if state.history["broken", default: 0] > 0 {
            key = "broken"
        } else if state.history["kept", default: 0] > 0 {
            key = "kept"
        } else {
            key = "neutral"
        }
        let lines: [SpiritTrials.Ending] =
            (try? SixRealms.read("dialogues")) ?? []
        let reaction = lines.first { $0.id == key }?.name ?? patron.line
        let replies = [patron.line, stage.quest.body, reaction]
        let prompts: [SpiritTrials.Ending] =
            (try? SixRealms.read("ai_instructions")) ?? []
        guard #available(iOS 26.0, *), SystemLanguageModel.default.isAvailable,
            let instructions = prompts.first?.name,
            let data = try? JSONEncoder().encode(state)
        else { return reaction }
        let tool = SpiritLedgerTool(
            snapshot: "\(stage.realm.name) · \(stage.quest.body)\n"
                + String(decoding: data, as: UTF8.self)
        )
        let session = LanguageModelSession(
            tools: [tool],
            instructions: "\(instructions) \(patron.name), \(stage.voice)"
        )
        do {
            let response = try await session.respond(
                to: "\(stage.id) · \(replies)"
            )
            guard
                let index = Int(
                    response.content.trimmingCharacters(
                        in: .whitespacesAndNewlines
                    )
                ),
                replies.indices.contains(index)
            else { return reaction }
            return replies[index]
        } catch { return reaction }
    }
}
