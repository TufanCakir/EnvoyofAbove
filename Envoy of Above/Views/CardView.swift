//
//  CardView.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

struct CardView: View {
    let cards: [CardDefinition]
    let remaining: Int
    let onConsume: (CardDefinition) -> Void
    let onClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selectedID: String?
    @State private var pendingID: String?
    private let gold = Color.envoyGold

    private var selectedCard: CardDefinition? {
        cards.first { $0.id == selectedID } ?? cards.first
    }
    private var pendingCard: CardDefinition? {
        cards.first { $0.id == pendingID }
    }
    private func canActivate(_ card: CardDefinition) -> Bool {
        remaining > 0 && card.consumable
    }

    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: 12) {
                header
                reserve
                EnvoyMenuDivider()
                if let card = selectedCard {
                    ScrollView {
                        if geometry.size.width >= 700 {
                            HStack(alignment: .top, spacing: 24) {
                                showcase(card).frame(maxWidth: 340)
                                information(card).frame(maxWidth: .infinity)
                            }
                        } else {
                            VStack(spacing: 16) {
                                showcase(card)
                                information(card)
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                    .scrollBounceBehavior(.basedOnSize)
                    deck
                    activation(card)
                } else {
                    emptyState
                }
            }
            .padding(16)
            .frame(maxWidth: 900)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background { EnvoyStudioBackground().ignoresSafeArea() }
        .preferredColorScheme(.dark)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { onClose() }
        .confirmationDialog(
            "Siegel aktivieren?",
            isPresented: Binding(
                get: { pendingID != nil },
                set: { if !$0 { pendingID = nil } }
            ),
            titleVisibility: .visible,
            presenting: pendingCard
        ) { card in
            Button("\(card.name) aktivieren") {
                pendingID = nil
                guard let current = cards.first(where: { $0.id == card.id }),
                    canActivate(current)
                else { return }
                onConsume(current)
            }
            Button("Abbrechen", role: .cancel) { pendingID = nil }
        } message: { card in
            Text(
                "Verbraucht eine Karte aus dem Pakt. Höllenfeuerwunden: +\(card.cost.hellfireWounds)."
            )
        }
        .onChange(of: remaining) { _, value in
            if value <= 0 { pendingID = nil }
        }
        .onChange(of: cards.map(\.id)) { _, ids in
            if let pendingID, !ids.contains(pendingID) { self.pendingID = nil }
        }
    }

    private var header: some View {
        HStack(spacing: 12) {
            GameIcon(id: "card").frame(width: 42, height: 42)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("INFERNAL CARDS").font(
                    .system(size: 21, weight: .medium, design: .serif)
                ).tracking(3).foregroundStyle(gold)
                    .accessibilityAddTraits(.isHeader)
                Text("GIFTS OF YARMA").font(
                    .system(size: 9, design: .monospaced)
                ).tracking(2).foregroundStyle(Color.envoyTextSecondary)
            }
            .lineLimit(1).minimumScaleFactor(0.65)
            Spacer(minLength: 4)
            Button(action: onClose) {
                GameIcon(id: "close").frame(width: 22, height: 22).frame(
                    width: 44,
                    height: 44
                ).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel("Kartenmenü schließen")
        }
    }

    private var reserve: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("PACT RESERVE").font(
                    .system(size: 10, design: .monospaced)
                ).tracking(2).foregroundStyle(Color.envoyTextSecondary)
                Text(
                    remaining > 0
                        ? "Karten im Kästchen" : "Keine Karten verfügbar"
                ).font(.caption).foregroundStyle(Color.envoyTextSecondary)
            }
            Spacer()
            Text(max(0, remaining).formatted()).font(
                .system(size: 28, weight: .light, design: .serif)
            ).monospacedDigit().foregroundStyle(
                remaining > 0 ? gold : Color.envoyMuted
            )
        }
        .padding(12).background(Color.envoySurface)
        .overlay {
            Rectangle().strokeBorder(gold.opacity(0.3)).allowsHitTesting(false)
        }
        .accessibilityElement(children: .combine)
    }

    private func showcase(_ card: CardDefinition) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                arrow(previous: true)
                artwork(card).frame(maxWidth: 220)
                arrow(previous: false)
            }
            Text(
                "\((cards.firstIndex { $0.id == card.id } ?? 0) + 1) / \(cards.count) · SEAL TYPES"
            )
            .font(.system(size: 10, design: .monospaced)).tracking(2)
            .foregroundStyle(Color.envoyTextSecondary)
        }.frame(maxWidth: .infinity)
    }

    private func arrow(previous: Bool) -> some View {
        Button {
            guard !cards.isEmpty else { return }
            let index = cards.firstIndex { $0.id == selectedCard?.id } ?? 0
            choose(
                cards[(index + (previous ? -1 : 1) + cards.count) % cards.count]
                    .id
            )
        } label: {
            Image(systemName: previous ? "chevron.left" : "chevron.right")
                .font(.system(size: 15, weight: .light)).foregroundStyle(gold)
                .frame(width: 44, height: 44).background(Color.envoySurface)
                .overlay { Rectangle().strokeBorder(gold.opacity(0.3)) }
                .contentShape(Rectangle())
        }.buttonStyle(.plain).disabled(cards.count <= 1).opacity(
            cards.count <= 1 ? 0.3 : 1
        )
        .accessibilityLabel(previous ? "Vorheriges Siegel" : "Nächstes Siegel")
    }

    private func artwork(_ card: CardDefinition) -> some View {
        let color = rarityColor(card.rarity)
        return ZStack {
            Rectangle().fill(Color.envoyVoid)
            Rectangle().fill(
                RadialGradient(
                    colors: [color.opacity(0.24), .clear],
                    center: .center,
                    startRadius: 0,
                    endRadius: 140
                )
            )
            Rectangle().strokeBorder(color, lineWidth: 1.5)
            Rectangle().strokeBorder(color.opacity(0.4)).padding(6)
            EnvoyMenuCorners().stroke(color, lineWidth: 2).padding(3)
            VStack(spacing: 10) {
                Text(card.rarity.rawValue.uppercased()).font(
                    .system(size: 10, design: .monospaced)
                ).tracking(3).foregroundStyle(color)
                Spacer(minLength: 0)
                ZStack {
                    Circle().strokeBorder(color.opacity(0.5))
                    Circle().strokeBorder(
                        color.opacity(0.3),
                        style: StrokeStyle(lineWidth: 1, dash: [2, 5])
                    ).padding(7)
                    Circle().strokeBorder(color.opacity(0.2)).padding(14)
                    ForEach(0..<4) { index in
                        VStack {
                            Rectangle().fill(color).frame(width: 5, height: 5)
                                .rotationEffect(.degrees(45))
                            Spacer(minLength: 0)
                        }
                        .rotationEffect(.degrees(Double(index) * 90))
                    }
                    GameIcon(id: card.iconID).padding(24)
                }.aspectRatio(1, contentMode: .fit)
                Spacer(minLength: 0)
                Rectangle().fill(color.opacity(0.4)).frame(height: 1)
                Text(card.name.uppercased()).font(
                    .system(size: 18, weight: .medium, design: .serif)
                ).tracking(1).foregroundStyle(color).multilineTextAlignment(
                    .center
                ).lineLimit(3).minimumScaleFactor(0.65)
                Text("INFERNAL CONTRACT").font(
                    .system(size: 8, design: .monospaced)
                ).tracking(2).foregroundStyle(Color.envoyTextSecondary)
            }.padding(16)
        }.aspectRatio(2.0 / 3.0, contentMode: .fit)
            .accessibilityElement(children: .combine)
    }

    private var deck: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(cards) { card in
                        let active = card.id == selectedCard?.id
                        Button {
                            choose(card.id)
                        } label: {
                            VStack(spacing: 4) {
                                GameIcon(id: card.iconID).frame(
                                    width: 32,
                                    height: 32
                                ).accessibilityHidden(true)
                                Text(card.name).font(
                                    .system(size: 9, design: .serif)
                                ).lineLimit(2).multilineTextAlignment(.center)
                            }.foregroundStyle(
                                active ? gold : Color.envoyTextSecondary
                            )
                            .frame(width: 76, height: 76).background(
                                active
                                    ? Color.envoyElevated : Color.envoySurface
                            )
                            .overlay {
                                Rectangle().strokeBorder(
                                    active
                                        ? gold
                                        : rarityColor(card.rarity).opacity(0.35)
                                )
                            }
                            .contentShape(Rectangle())
                        }.buttonStyle(.plain).id(card.id)
                            .accessibilityAddTraits(active ? .isSelected : [])
                    }
                }
            }.scrollIndicators(.hidden)
                .onChange(of: selectedCard?.id) { _, id in
                    if let id {
                        withAnimation(
                            reduceMotion ? nil : .easeInOut(duration: 0.2)
                        ) { proxy.scrollTo(id, anchor: .center) }
                    }
                }
        }
    }

    private func information(_ card: CardDefinition) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("SEAL DETAILS").font(.system(size: 12, design: .serif))
                .tracking(3).foregroundStyle(gold)
            Text(card.description).font(.system(.subheadline, design: .serif))
                .foregroundStyle(Color.envoyTextPrimary).fixedSize(
                    horizontal: false,
                    vertical: true
                )
            EnvoyMenuDivider()
            detail("EFFECT", card.effect.displayName)
            detail(
                "DURATION",
                card.effect.duration > 0
                    ? "\(card.effect.duration.formatted()) s" : "Instant"
            )
            detail(
                "HELLFIRE WOUNDS",
                "+\(card.cost.hellfireWounds)",
                color: .envoyDanger
            )
            detail("BLESSABLE", card.blessable ? "Yes" : "No")
        }.padding(14).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.envoySurface)
            .overlay {
                Rectangle().strokeBorder(gold.opacity(0.25)).allowsHitTesting(
                    false
                )
            }
    }

    private func detail(_ title: String, _ value: String, color: Color? = nil)
        -> some View
    {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(title).font(.system(size: 10, design: .monospaced))
                .foregroundStyle(Color.envoyTextSecondary)
            Spacer(minLength: 4)
            Text(value).font(.system(size: 12, design: .monospaced))
                .foregroundStyle(color ?? gold).multilineTextAlignment(
                    .trailing
                )
        }.accessibilityElement(children: .combine)
    }

    private func activation(_ card: CardDefinition) -> some View {
        VStack(spacing: 6) {
            Button {
                pendingID = card.id
            } label: {
                Text(
                    remaining <= 0 ? "PACT RESERVE EMPTY" : "SIEGEL AKTIVIEREN"
                ).frame(maxWidth: .infinity)
            }.buttonStyle(EnvoyMenuButtonStyle()).disabled(
                !canActivate(card) || pendingID != nil
            )
            Text("Every gift has its price.").font(
                .system(size: 12, design: .serif)
            ).italic().foregroundStyle(Color.envoyTextSecondary)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            Spacer()
            GameIcon(id: "card").frame(width: 72, height: 72).opacity(0.3)
            Text("NO SEALS").font(.system(size: 22, design: .serif)).tracking(4)
                .foregroundStyle(gold)
            Text("Keine Siegel verfügbar.").font(.subheadline).foregroundStyle(
                Color.envoyTextSecondary
            )
            Spacer()
        }.frame(maxWidth: .infinity)
    }

    private func choose(_ id: String) {
        withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) {
            selectedID = id
        }
    }

    private func rarityColor(_ rarity: CardRarity) -> Color {
        switch rarity {
        case .common:
            .rarityCommon
        case .uncommon:
            .rarityUncommon
        case .rare:
            .rarityRare
        case .epic:
            .rarityEpic
        case .legendary:
            .rarityLegendary
        case .divine:
            .rarityDivine
        }
    }
}
