//
//  SpiritPanel.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 18.12.26.
//

import SwiftUI

struct SpiritPanel: View {
    let scene: GameScene
    let arena: Bool
    let close: () -> Void
    var enterWorld: () -> Void = {}
    var shrineOpen = false
    @Environment(\.locale) private var locale
    @Environment(PlayerManager.self) private var manager
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var page = Page.route
    @State private var voice = ""
    private let gold = Color(hex: "#C6A15B")
    private let ink = Color(hex: "#08090C")
    private var state: SpiritJourney {
        manager.status.spirit ?? SpiritJourney()
    }

    private enum Page: String, CaseIterable {
        case route = "門 Reise"
        case shrine = "祭 Schrein"
        case bag = "符 Siegel"
        case book = "典 Codex"
    }

    private static let colors: [SpiritTrials.Ending] =
        (try? SixRealms.read("visual_profiles")) ?? []

    private func change(_ update: (inout SpiritJourney) -> Void) {
        var next = state
        update(&next)
        guard next != state else { return }
        voice = ""
        manager.update { $0.spirit = next }
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 4) {
                ForEach(Page.allCases, id: \.self) { item in
                    Button {
                        page = item
                    } label: {
                        VStack(spacing: 2) {
                            Text(String(item.rawValue.prefix(1))).font(.title3)
                            Text(
                                LocalizedStringKey(
                                    String(item.rawValue.dropFirst(2))
                                )
                            )
                            .font(.caption.bold())
                            Rectangle().fill(item == page ? gold : Color.clear)
                                .frame(height: 1)
                        }
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .contentShape(Rectangle())
                    }
                    .foregroundStyle(item == page ? gold : Color.white)
                    .accessibilityAddTraits(item == page ? .isSelected : [])
                }
                Button("Zurück", systemImage: "xmark", action: close)
                    .labelStyle(.iconOnly)
                    .frame(width: 44, height: 44)
                    .background(Color(hex: "#681C24"), in: Circle())
            }
            .buttonStyle(.plain)
            .padding(.horizontal)
            ScrollView {
                VStack(alignment: .leading, spacing: 15) {
                    switch SpiritTrials.bundled {
                    case .success(let db):
                        content(db)
                    case .failure(let error):
                        Text(
                            "Die Welt konnte nicht geladen werden. \(error.localizedDescription)"
                        )
                    }
                }
                .frame(maxWidth: 720, alignment: .leading)
                .padding()
                .frame(maxWidth: .infinity)
            }
            .id(page)
        }
        .onAppear { if shrineOpen { page = .shrine } }
        .padding(.vertical, 8)
        .background(ink.ignoresSafeArea())
        .foregroundStyle(Color(hex: "#E8E5DC"))
        .font(.system(.body, design: .serif))
        .buttonStyle(TempleButton())
    }

    @ViewBuilder private func content(_ db: SpiritTrials) -> some View {
        switch page {
        case .route:
            if state.fallen {
                heading("冥界 · Zwischen den Ufern")
                Text(state.message)
                Button("Mit den Seelenbegleitern zurückkehren") {
                    change {
                        $0.fallen = false
                        $0.message = ""
                    }
                }
                Button("Yarma anhören und seine Schuld bezeugen") {
                    change {
                        $0.fallen = false
                        $0.trust["yarma", default: 0] += 1
                        $0.shift(-12, db.laws)
                        $0.message =
                            db.laws.world.patrons.first { $0.id == "yarma" }?
                            .line ?? ""
                    }
                }
            } else if let stage = db.next(state) {
                banner(stage)
                Text(stage.quest.body)
                if !state.message.isEmpty {
                    Text(state.message).foregroundStyle(gold)
                }
                if state.active {
                    exploration(stage, db)
                    battle(stage, db)
                } else if scene.stage != nil {
                    Text(
                        "Folge dem Pfeil zum Tor, um zum nächsten Auftrag zu gelangen."
                    )
                } else {
                    Text(stage.patron.line).italic()
                    if manager.status.journey.completed < stage.quest.chapter {
                        Text(
                            "Die Spur führt zurück in die Menschenwelt. Schließe das nächste Kapitel am goldenen Tor der Arena ab."
                        )
                        Button(
                            "Der Spur in die Arena folgen",
                            action: enterWorld
                        )
                        .buttonStyle(TempleButton(primary: true))
                    } else {
                        Button(
                            "Auftrag annehmen und Tor öffnen",
                            action: enterWorld
                        )
                        .buttonStyle(TempleButton(primary: true))
                    }
                    Button("Mit \(stage.patron.name) sprechen") {
                        let snapshot = state
                        Task {
                            let line = await SpiritOracle.speak(
                                snapshot,
                                stage: stage
                            )
                            if snapshot == state { voice = line }
                        }
                    }
                    if !voice.isEmpty { Text(voice).italic() }
                    Text(
                        "Am Schrein kannst du vor der Reise meditieren und einen Eid ablegen."
                    )
                }
            } else {
                heading("輪迴 · Der letzte Gast")
                Text(db.ending(state) ?? "")
            }
        case .shrine: shrine(db)
        case .bag: inventory(db)
        case .book: SpiritCodex(db: db, state: state)
        }
    }

    private func heading(_ title: String) -> some View {
        Text(title).font(.system(.title2, design: .serif).bold())
            .foregroundStyle(gold)
    }

    private func banner(_ stage: SpiritTrials.Stage) -> some View {
        let color = Color(
            hex: Self.colors.first { $0.id == stage.realm.id }?.name
                ?? "#681C24"
        )
        return HStack {
            VStack(alignment: .leading, spacing: 5) {
                Text(stage.realm.name).font(.callout)
                heading(stage.place.name)
                Text(stage.judge ?? stage.patron.name)
                Text(stage.place.law).font(.footnote)
            }
            Spacer()
            EnvoySigil().stroke(gold, lineWidth: 1.5)
                .frame(width: 36, height: 44)
                .padding(6)
                .background(Color(hex: "#681C24"))
                .rotationEffect(
                    .degrees(scene.combat.manifestSeconds > 0 ? 180 : 0)
                )
                .animation(
                    reduceMotion ? nil : .easeInOut,
                    value: scene.combat.manifestSeconds > 0
                )
                .accessibilityHidden(true)
        }
        .padding()
        .frame(minHeight: 174)
        .background {
            TempleGate(color: color, realm: stage.realm.id)
                .overlay(
                    LinearGradient(
                        colors: [ink.opacity(0.94), ink.opacity(0.3)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
        }
        .overlay(Rectangle().stroke(gold.opacity(0.45)))
    }

    @ViewBuilder private func exploration(
        _ stage: SpiritTrials.Stage,
        _ db: SpiritTrials
    ) -> some View {
        let rank = db.laws.ranks[stage.place.rank]
        if state.history["path." + stage.id] == nil {
            Text("Folge dem Pfeil zu 跡 · \(stage.place.path).")
        } else if state.history["clue." + stage.id] == nil {
            Text(
                "隱 · Im Nordwesten liegt eine Spur. Du brauchst \(rank.name) und Yin oder ein Artefakt."
            )
        } else if state.history["verdict." + stage.id] == nil {
            Text(
                "Die Spur unterbricht den ersten Gegenschlag. Wem vertraust du sie an?"
            )
            grid {
                Button("Gericht · +5 Nachhall") {
                    change { $0.arbitrate(db, publish: true) }
                }
                Button("Yarma · Panzer lösen") {
                    change { $0.arbitrate(db, publish: false) }
                }
            }
        }
    }

    private func resources(_ db: SpiritTrials, all: Bool) -> some View {
        let ids =
            all ? ["life", "qi", "soul", "karma", "divine"] : ["life", "qi"]
        return VStack(alignment: .leading, spacing: 6) {
            ForEach(ids, id: \.self) { id in
                if let pool = db.laws.rules.pools[id] {
                    let value =
                        id == "life"
                        ? Int(scene.combat.health) : state.stock[id, default: 0]
                    let maximum =
                        id == "life"
                        ? Int(scene.combat.maxHealth) : pool.capacity
                    Text("\(pool.name)  \(value) / \(maximum)").font(
                        .callout.monospacedDigit()
                    )
                    ProgressView(value: Double(value), total: Double(maximum))
                        .tint(Color(hex: id == "life" ? "#A52A35" : "#517DAD"))
                        .accessibilityHidden(true)
                }
            }
            if let rank = db.laws.ranks.last(where: {
                $0.points <= state.points
            }) {
                Text("\(rank.technique) · Schlag +\(rank.bonus)")
            }
            Text(
                "陰  \(state.polarity)  陽  ·  \(db.laws.ranks.last { $0.points <= state.points }?.name ?? "")  \(state.points)"
            )
        }
    }

    @ViewBuilder private func battle(
        _ stage: SpiritTrials.Stage,
        _ db: SpiritTrials
    ) -> some View {
        if let rule = db.laws.contracts.first(where: { $0.id == state.contract }
        ),
            let vow = db.laws.choices.first(where: { $0.id == rule.vow })
        {
            Text(
                "Eid · \(vow.name) bewahrt den Vertrag. Andere Ausgänge kosten \(rule.breach) Vertrauen."
            )
            .foregroundStyle(gold)
        }
        let foe = stage.spirit
        let phases = db.laws.rules.phases.filter {
            state.targets(stage).contains($0.id)
        }
        Text(
            "\(foe.kind) \(foe.name) · \(foe.hp - state.wounds) / \(foe.hp) · \(foe.motive)"
        )
        Text(phases.map(\.name).joined(separator: " + ")).foregroundStyle(gold)
        if state.armor { Text("Panzer aktiv · Glutbrief bricht ihn") }
        resources(db, all: false)
        let choices = db.laws.choices.filter { state.canResolve($0.id, db) }
        if !choices.isEmpty && scene.canReachGuardian() {
            grid {
                ForEach(choices) { choice in
                    Button(choice.name) {
                        scene.resolveGuardian(choice.id)
                        close()
                        voice = ""
                    }
                }
            }
        }
        if !scene.canReachGuardian() {
            Text(
                "Nähere dich dem Wesen mit freier Sicht, um über sein Schicksal zu entscheiden."
            )
        }
        if state.wounds < foe.hp {
            Button("Siegel und Manifestation") { page = .bag }
            Button("In die Welt zurück", action: close)
            Text(
                "Ab \(db.laws.gate.threshold) % Restleben kannst du nach einem Talisman ohne Panzer versiegeln. Halte dafür \(db.laws.gate.cost) 靈力 bereit. Yin erleichtert Gespräche, Yang erlaubt Verbannung, Balance ermöglicht Reinigung."
            )
            .font(.footnote)
        }
    }

    private func grid<Content: View>(@ViewBuilder content: () -> Content)
        -> some View
    {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 146))],
            content: content
        )
    }

    @ViewBuilder private func shrine(_ db: SpiritTrials) -> some View {
        resources(db, all: true)
        if (state.active && !shrineOpen) || state.fallen {
            Text("Suche 祭 am Eingang der Karte auf.")
        } else {
            Button("Meditieren · Erholen und ausgleichen") {
                change {
                    $0.meditate(
                        db.laws,
                        practice: db.archive.rewards["practice", default: 1]
                    )
                }
                scene.combat.health = min(
                    scene.combat.maxHealth,
                    scene.combat.health
                        + CGFloat(db.laws.rules.pools["life"]?.regen ?? 0)
                )
            }
            if let stage = db.next(state) {
                heading(stage.patron.name)
                Text("Vertrauen \(state.trust[stage.patron.id, default: 0])")
                grid {
                    ForEach(db.laws.rites) { rite in
                        Button("\(rite.name) · \(rite.cost) 靈力") {
                            change { $0.rite(rite.id, db) }
                        }
                        .disabled(
                            state.stock["qi", default: 0] < rite.cost
                                || (rite.id == "bless" && state.contract == nil)
                        )
                    }
                }
                Text(state.message)
                heading("神契 · Ein Eid zur Zeit")
                Text(
                    "Ein Wechsel oder eine andere Entscheidung bricht den Eid. Eine Gabe stärkt das Vertrauen des aktuellen Auftraggebers."
                )
                ForEach(db.laws.contracts) { rule in
                    if let patron = db.laws.world.patrons.first(where: {
                        $0.id == rule.id
                    }),
                        rule.id == stage.patron.id
                            || state.trust[rule.id, default: 0] >= rule.trust
                            || rule.id == state.contract
                    {
                        let vow =
                            db.laws.choices.first { $0.id == rule.vow }?.name
                            ?? ""
                        Button(
                            "\(patron.name) · \(vow) \(state.contract == rule.id ? "✓" : "")"
                        ) {
                            change { $0.sign(rule.id, db.laws) }
                        }
                        .disabled(
                            state.contract == rule.id
                                || state.trust[rule.id, default: 0] < rule.trust
                        )
                    }
                }
            }
        }
    }

    @ViewBuilder private func inventory(_ db: SpiritTrials) -> some View {
        heading("符 · Talismane")
        Text(
            "靈力 \(state.stock["qi", default: 0]) · 神力 \(state.stock["divine", default: 0]) · 業力 \(state.stock["karma", default: 0])"
        )
        if arena && !state.fallen,
            let form = db.laws.forms.first(where: { $0.id == state.contract })
        {
            Button("Manifestieren · \(form.cost) 神力 · \(form.duration * 3) s") {
                if scene.manifest() { close() }
            }.disabled(
                state.stock["divine", default: 0] < form.cost
                    || scene.combat.manifestSeconds > 0
            )
        }
        let price = db.archive.blessings["upgrade", default: 5]
        Text(
            "\(price) Nachhallpunkte und das Vertrauen von Yarma oder der zugehörigen Figur ermöglichen einen Segen."
        )
        ForEach(db.laws.rules.seals) { seal in
            let patron = db.laws.world.patrons.first { $0.id == seal.patron }
            let level = state.upgrades[seal.id, default: 0]
            let translated =
                db.archive.translations.first { $0.id == seal.id }?.name
                ?? seal.name
            Text(
                "\(locale.language.languageCode == "en" ? translated : seal.name) · \(seal.rarity) · \(patron?.name ?? "")"
            ).foregroundStyle(gold)
            Text(
                "\(seal.effect) · \(seal.power + level * 4) Kraft · 陰陽 \(seal.shift) · ↻ \(seal.cooldown)"
            )
            if arena && !state.fallen {
                let remaining = scene.combat.sealCooldowns[seal.id, default: 0]
                let cost = state.cost(of: seal, in: scene.stage)
                Button("Wirken · \(cost) 靈力") {
                    if scene.cast(seal) { close() }
                }.disabled(
                    state.stock["qi", default: 0] < cost || remaining > 0
                )
                if remaining > 0 { Text("Bereit in \(Int(ceil(remaining))) s") }
            }
            Button("Segnen · \(level) / \(seal.limit)") {
                change { $0.upgrade(seal, db) }
            }
            .disabled(
                state.active || state.fallen || level >= seal.limit
                    || state.stock["karma", default: 0] < price
                    || max(
                        state.trust["yarma", default: 0],
                        state.trust[seal.patron, default: 0]
                    ) < 1
            )
        }
        heading("法器 · Fundstücke")
        ForEach(db.stages.filter { state.completed.contains($0.id) }) { stage in
            Button(
                "\(stage.relic.name) · \(stage.place.name) \(state.artifact == stage.id ? "✓" : "")"
            ) {
                change { $0.artifact = stage.id }
            }
            .disabled(state.active)
            Text(stage.relic.lore)
            if state.bound.contains(stage.id) {
                Text("\(stage.spirit.name) · \(stage.spirit.motive)")
                grid {
                    Button("Freilassen") {
                        change {
                            $0.release(stage.id, recruit: false, laws: db.laws)
                        }
                    }
                    Button("Begleiter") {
                        change {
                            $0.release(stage.id, recruit: true, laws: db.laws)
                        }
                    }
                }.disabled(state.active)
            }
        }
    }

}

private struct TempleButton: ButtonStyle {
    var primary = false
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.callout, design: .serif).bold())
            .frame(maxWidth: .infinity, minHeight: 44)
            .padding(.horizontal, 8)
            .background(
                Color(
                    hex: configuration.isPressed
                        ? "#347C65" : (primary ? "#681C24" : "#123D32")
                )
            )
            .overlay(Rectangle().stroke(Color(hex: "#C6A15B").opacity(0.5)))
            .opacity(enabled ? 1 : 0.5)
    }
}

#Preview("Regenmarkt") {
    SpiritPanel(
        scene: GameScene(size: CGSize(width: 390, height: 844)),
        arena: true,
        close: {}
    )
    .environment(
        PlayerManager(
            defaults: UserDefaults(suiteName: "EnvoyPreview") ?? .standard
        )
    )
    .environment(GameMusic())
}
