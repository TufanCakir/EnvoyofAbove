//
//  SpiritBelt.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 18.12.26.
//

import SwiftUI

struct SpiritBelt: View {
    let scene: GameScene
    let db: SpiritTrials
    let state: SpiritJourney
    private let gold = Color(hex: "#C6A15B")

    var body: some View {
        VStack(spacing: 3) {
            HStack(spacing: 12) {
                Text("靈力 \(state.stock["qi", default: 0])")
                Text("陰 \(state.polarity) 陽")
                if state.contract != nil {
                    Text("神力 \(state.stock["divine", default: 0])")
                }
                if state.shield > 0 {
                    Label(state.shield.formatted(), systemImage: "shield.fill")
                }
            }
            .font(.caption.bold().monospacedDigit())
            .foregroundStyle(gold)
            HStack(spacing: 4) {
                ForEach(db.laws.rules.seals) { seal in
                    let cost = state.cost(of: seal, in: scene.stage)
                    let time = scene.combat.sealCooldowns[seal.id, default: 0]
                    Button {
                        scene.cast(seal)
                    } label: {
                        symbol(
                            String(seal.name.prefix(1)),
                            value: time > 0
                                ? "↻\(Int(ceil(time)))" : cost.formatted()
                        )
                    }
                    .accessibilityLabel("\(seal.name), \(cost) Geist")
                    .disabled(time > 0 || state.stock["qi", default: 0] < cost)
                }
                if let form = db.laws.forms.first(where: {
                    $0.id == state.contract
                }) {
                    let seconds = scene.combat.manifestSeconds
                    Button {
                        scene.manifest()
                    } label: {
                        symbol(
                            "神",
                            value: seconds > 0
                                ? "\(seconds)s" : form.cost.formatted()
                        )
                    }
                    .accessibilityLabel(
                        "Manifestation, \(form.cost) göttliche Kraft"
                    )
                    .disabled(
                        seconds > 0
                            || state.stock["divine", default: 0] < form.cost
                    )
                }
            }
            .buttonStyle(.borderless)
            .tint(gold)
        }
        .padding(5)
        .background(
            Color(hex: "#08090C").opacity(0.86),
            in: RoundedRectangle(cornerRadius: 10)
        )
    }

    private func symbol(_ mark: String, value: String) -> some View {
        VStack(spacing: 0) {
            Text(mark).font(.headline)
            Text(value).font(.caption2.monospacedDigit())
        }
        .frame(width: 44, height: 44)
        .background(
            Color(hex: "#123D32"),
            in: RoundedRectangle(cornerRadius: 5)
        )
    }
}
