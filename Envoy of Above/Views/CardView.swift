//
//  CardView.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

struct CardView: View {

    // MARK: - Properties

    let cards: [CardDefinition]
    let onConsume: (CardDefinition) -> Void
    let onClose: () -> Void

    @State private var selectedID: String?
    @State private var pendingCard: CardDefinition?

    @Environment(\.accessibilityReduceMotion)
    private var reduceMotion

    private let gold = EnvoyMenuTheme.gold

    // MARK: - Selection

    private var selectedCard: CardDefinition? {

        cards.first {
            $0.id == selectedID
        } ?? cards.first
    }

    private var selectedIndex: Int {

        cards.firstIndex {
            $0.id == selectedCard?.id
        } ?? 0
    }

    // MARK: - Body

    var body: some View {

        ZStack {

            Color.black
                .opacity(0.96)
                .ignoresSafeArea()

            VStack(spacing: 16) {

                header

                EnvoyMenuDivider()

                if let card = selectedCard {

                    ScrollView {

                        VStack(spacing: 20) {

                            cardSelector(card)

                            pageIndicators

                            cardInformation(card)

                            consumeButton(card)
                        }
                        .padding(.vertical, 12)
                    }
                    .scrollIndicators(.hidden)
                    .scrollBounceBehavior(.basedOnSize)

                } else {

                    emptyState
                }

                EnvoyMenuDivider()

                footer
            }
            .padding(24)
            .frame(maxWidth: 560)
        }
        .preferredColorScheme(.dark)
        .confirmationDialog(
            "Accept the power and its price?",
            isPresented: Binding(
                get: { pendingCard != nil },
                set: { presented in
                    if !presented {
                        pendingCard = nil
                    }
                }
            ),
            titleVisibility: .visible,
            presenting: pendingCard
        ) { card in

            Button("Consume \(card.name)") {

                pendingCard = nil
                onConsume(card)
            }

            Button("Cancel", role: .cancel) {

                pendingCard = nil
            }

        } message: { card in

            Text(
                "This card will inflict \(card.cost.hellfireWounds) hellfire wound(s)."
            )
        }
    }

    // MARK: - Header

    private var header: some View {

        HStack(spacing: 12) {

            GameIcon(id: "card")
                .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 5) {

                Text("INFERNAL CARDS")
                    .font(
                        .system(
                            size: 20,
                            weight: .light,
                            design: .serif
                        )
                    )
                    .tracking(3)
                    .foregroundStyle(gold)

                Text("GIFTS OF THE CROWN PRINCE")
                    .font(
                        .system(
                            size: 8,
                            design: .monospaced
                        )
                    )
                    .tracking(1)
                    .foregroundStyle(.secondary)
            }

            Spacer(minLength: 4)

            Button(action: onClose) {

                GameIcon(id: "close")
                    .frame(width: 22, height: 22)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close cards")
        }
    }

    // MARK: - Card Selector

    private func cardSelector(
        _ card: CardDefinition
    ) -> some View {

        HStack(spacing: 16) {

            navigationButton(
                previous: true
            )

            cardArtwork(card)
                .frame(maxWidth: 220)
                .id(card.id)

            navigationButton(
                previous: false
            )
        }
        .frame(maxWidth: .infinity)
    }

    private func navigationButton(
        previous: Bool
    ) -> some View {

        Button {

            selectCard(
                offset: previous ? -1 : 1
            )

        } label: {

            CardArrow(previous: previous)
                .stroke(
                    gold,
                    style: StrokeStyle(
                        lineWidth: 1.5,
                        lineCap: .round,
                        lineJoin: .round
                    )
                )
                .frame(width: 10, height: 18)
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .disabled(cards.count <= 1)
        .opacity(cards.count <= 1 ? 0.25 : 1)
        .accessibilityLabel(
            previous ? "Previous card" : "Next card"
        )
    }

    // MARK: - Artwork

    private func cardArtwork(
        _ card: CardDefinition
    ) -> some View {

        let color = rarityColor(card.rarity)

        return ZStack {

            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [
                            color.opacity(0.16),
                            Color.black,
                            color.opacity(0.06),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Rectangle()
                .strokeBorder(color, lineWidth: 1.5)

            Rectangle()
                .strokeBorder(
                    color.opacity(0.35),
                    lineWidth: 1
                )
                .padding(7)

            VStack(spacing: 16) {

                Text(card.rarity.rawValue.uppercased())
                    .font(
                        .system(
                            size: 10,
                            design: .monospaced
                        )
                    )
                    .tracking(3)
                    .foregroundStyle(color)

                Spacer(minLength: 0)

                ZStack {

                    Circle()
                        .strokeBorder(
                            color.opacity(0.3)
                        )

                    Circle()
                        .strokeBorder(
                            color.opacity(0.15),
                            style: StrokeStyle(
                                lineWidth: 1,
                                dash: [2, 5]
                            )
                        )
                        .padding(8)

                    GameIcon(id: card.iconID)
                        .padding(24)
                }
                .aspectRatio(1, contentMode: .fit)

                Spacer(minLength: 0)

                Rectangle()
                    .fill(color.opacity(0.4))
                    .frame(height: 1)

                Text(card.name.uppercased())
                    .font(
                        .system(
                            size: 18,
                            weight: .light,
                            design: .serif
                        )
                    )
                    .tracking(2)
                    .foregroundStyle(color)
                    .multilineTextAlignment(.center)

                Text("INFERNAL CONTRACT")
                    .font(
                        .system(
                            size: 8,
                            design: .monospaced
                        )
                    )
                    .tracking(2)
                    .foregroundStyle(.secondary)
            }
            .padding(20)
        }
        .aspectRatio(2.0 / 3.0, contentMode: .fit)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Page Indicators

    private var pageIndicators: some View {

        HStack(spacing: 8) {

            ForEach(cards) { card in

                Button {

                    withAnimation(
                        reduceMotion
                            ? nil
                            : .easeInOut(duration: 0.2)
                    ) {
                        selectedID = card.id
                    }

                } label: {

                    Circle()
                        .fill(
                            card.id == selectedCard?.id
                                ? gold
                                : gold.opacity(0.2)
                        )
                        .frame(width: 6, height: 6)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(card.name)
            }
        }
    }

    // MARK: - Information

    private func cardInformation(
        _ card: CardDefinition
    ) -> some View {

        VStack(spacing: 14) {

            Text(card.description)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            EnvoyMenuDivider()

            informationRow(
                "EFFECT",
                value: card.effect.displayName
            )

            informationRow(
                "DURATION",
                value: card.effect.duration > 0
                    ? "\(card.effect.duration.formatted()) s"
                    : "Instant"
            )

            informationRow(
                "HELLFIRE WOUNDS",
                value: "+\(card.cost.hellfireWounds)",
                color: .red
            )

            informationRow(
                "BLESSABLE",
                value: card.blessable ? "Yes" : "No"
            )
        }
    }

    private func informationRow(
        _ title: String,
        value: String,
        color: Color? = nil
    ) -> some View {

        HStack {

            Text(title)
                .font(
                    .system(
                        size: 10,
                        design: .monospaced
                    )
                )
                .tracking(1)
                .foregroundStyle(.secondary)

            Spacer()

            Text(value)
                .font(
                    .system(
                        size: 13,
                        design: .monospaced
                    )
                )
                .foregroundStyle(color ?? gold)
        }
    }

    // MARK: - Consume

    private func consumeButton(
        _ card: CardDefinition
    ) -> some View {

        VStack(spacing: 12) {

            Button {

                pendingCard = card

            } label: {

                Text("CONSUME CARD")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(EnvoyMenuButtonStyle())
            .disabled(!card.consumable)

            Text("Every gift has its price.")
                .font(
                    .system(
                        size: 12,
                        design: .serif
                    )
                )
                .italic()
                .foregroundStyle(.secondary)
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {

        VStack(spacing: 20) {

            Spacer()

            GameIcon(id: "card")
                .frame(width: 80, height: 80)
                .opacity(0.25)

            Text("NO CARDS")
                .font(
                    .system(
                        size: 22,
                        design: .serif
                    )
                )
                .tracking(4)
                .foregroundStyle(gold)

            Text("The Crown Prince has granted no further gifts.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            Spacer()
        }
        .frame(maxWidth: .infinity)
    }

    // MARK: - Footer

    private var footer: some View {

        HStack {

            Text("AVAILABLE CARDS")

            Spacer()

            Text("\(cards.count)")
                .foregroundStyle(gold)
                .monospacedDigit()
        }
        .font(
            .system(
                size: 10,
                design: .monospaced
            )
        )
        .tracking(2)
        .foregroundStyle(.secondary)
    }

    // MARK: - Navigation

    private func selectCard(offset: Int) {

        guard !cards.isEmpty else { return }

        let index = (selectedIndex + offset + cards.count) % cards.count

        withAnimation(
            reduceMotion
                ? nil
                : .easeInOut(duration: 0.2)
        ) {
            selectedID = cards[index].id
        }
    }

    // MARK: - Rarity

    private func rarityColor(
        _ rarity: CardRarity
    ) -> Color {

        switch rarity {

        case .common:
            .gray

        case .rare:
            Color(red: 0.56, green: 0.68, blue: 0.85)

        case .epic:
            Color(red: 0.69, green: 0.54, blue: 0.85)

        case .legendary:
            gold

        case .divine:
            Color(red: 0.96, green: 0.92, blue: 0.76)
        }
    }
}

// MARK: - Procedural Arrow

private struct CardArrow: Shape {

    let previous: Bool

    func path(in rect: CGRect) -> Path {

        var path = Path()

        let startX =
            previous
            ? rect.maxX
            : rect.minX

        let endX =
            previous
            ? rect.minX
            : rect.maxX

        path.move(
            to: CGPoint(x: startX, y: rect.minY)
        )

        path.addLine(
            to: CGPoint(x: endX, y: rect.midY)
        )

        path.addLine(
            to: CGPoint(x: startX, y: rect.maxY)
        )

        return path
    }
}

#Preview {

    CardView(
        cards: (try? CardLoader.loadAll()) ?? [],
        onConsume: { card in
            print("Consumed:", card.name)
        },
        onClose: {}
    )
}
