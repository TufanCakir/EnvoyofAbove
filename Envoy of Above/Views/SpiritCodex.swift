//
//  SpiritCodex.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 18.12.26.
//

import SwiftUI

struct SpiritCodex: View {
    typealias Category = SixRealms.Entry.Category
    let db: SpiritTrials
    let state: SpiritJourney
    @AppStorage("envoy.codex.english") private var english = false
    @State private var section = Category.legend
    @State private var expanded: String?
    private let gold = Color(hex: "#C6A15B")
    private var unlocked: Set<String> { state.discoveries ?? [] }
    private var entries: [SixRealms.Entry] {
        db.laws.world.codex.filter { $0.category == section }
    }

    private func title(_ item: Category) -> String {
        switch item {
        case .deity: english ? "神 Deities" : "神 Gottheiten"
        case .spirit: english ? "靈 Spirits" : "靈 Spirituelle Wesen"
        case .realm: english ? "界 Realms" : "界 Reiche"
        case .court: english ? "殿 Courts" : "殿 Unterweltgerichte"
        case .seal: english ? "符 Talismans" : "符 Talismane"
        case .artifact: english ? "器 Artifacts" : "器 Artefakte"
        case .legend: english ? "傳 Legends" : "傳 Legenden"
        }
    }

    private func origin(_ source: SixRealms.Entry.Origin) -> String {
        switch source {
        case .fiction: english ? "Envoy · Fiction" : "Envoy · Spielfiktion"
        case .literature: english ? "Literature" : "Literarische Vorlage"
        case .tradition: english ? "Tradition" : "Überlieferung"
        case .religion:
            english ? "Religious tradition" : "Religiöser Hintergrund"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("典").font(.largeTitle).padding(8).background(
                    Color(hex: "#681C24")
                )
                VStack(alignment: .leading) {
                    Text(english ? "The Ash Archive" : "Archiv der Asche")
                        .font(.system(.title2, design: .serif).bold())
                    Text("\(unlocked.count) / \(db.laws.world.codex.count)")
                        .font(.caption.monospacedDigit())
                }
                Spacer()
                Button(english ? "DE" : "EN") { english.toggle() }
                    .buttonStyle(.plain)
                    .frame(minWidth: 44, minHeight: 44)
                    .accessibilityLabel(english ? "Deutsch" : "English")
            }
            .foregroundStyle(gold)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 146))], spacing: 6)
            {
                ForEach(Category.allCases, id: \.self) { item in
                    Button {
                        section = item
                        expanded = nil
                    } label: {
                        Text(title(item)).font(.callout.weight(.medium))
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .padding(.horizontal, 4)
                            .background(
                                Color(
                                    hex: section == item ? "#681C24" : "#123D32"
                                )
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(section == item ? .isSelected : [])
                }
            }
            HStack {
                Text(title(section)).bold()
                Spacer()
                Text(
                    "\(entries.filter { unlocked.contains($0.id) }.count) / \(entries.count)"
                )
            }
            .foregroundStyle(gold)
            if !entries.contains(where: { unlocked.contains($0.id) }) {
                Text(
                    english
                        ? "Walk the paths, meet their keepers and use your seals to reveal these pages."
                        : "Erkunde die Wege, begegne ihren Hütern und wirke Siegel, um diese Seiten zu enthüllen."
                )
                .font(.callout).italic()
            }
            ForEach(
                entries.sorted {
                    unlocked.contains($0.id) && !unlocked.contains($1.id)
                }
            ) { entry in
                Rectangle().fill(gold.opacity(0.35)).frame(height: 1)
                if unlocked.contains(entry.id) {
                    let open = entry.id == expanded
                    Button {
                        expanded = open ? nil : entry.id
                    } label: {
                        HStack {
                            Text(english ? entry.englishName : entry.name).font(
                                .headline
                            )
                            Spacer()
                            Image(
                                systemName: open ? "chevron.up" : "chevron.down"
                            )
                        }
                        .frame(minHeight: 44).contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(gold)
                    if open {
                        Text(origin(entry.origin)).font(.caption.bold())
                            .foregroundStyle(gold)
                        Text(english ? entry.englishBody : entry.body)
                            .lineSpacing(5)
                        if entry.category == .deity {
                            Text(
                                english
                                    ? "Trust \(state.trust[entry.ref, default: 0])"
                                    : "Vertrauen \(state.trust[entry.ref, default: 0])"
                            )
                        }
                    }
                } else {
                    Label(
                        english ? "Undiscovered" : "Unentdeckt",
                        systemImage: "lock"
                    )
                    .foregroundStyle(Color(hex: "#B7B6B2")).font(.callout)
                }
            }
        }
        .padding(14)
        .background(
            LinearGradient(
                colors: [Color(hex: "#18201E"), Color(hex: "#100F13")],
                startPoint: .top,
                endPoint: .bottom
            )
        )
        .overlay(Rectangle().stroke(gold.opacity(0.55)))
    }
}
