//
//  InventoryView.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

struct InventoryView: View {

    let items: [InventoryItem]
    let capacity: Int
    let coins: Int
    let sigil: Int

    let onClose: () -> Void

    @State private var selectedCategory: InventoryCategory = .all
    @State private var selectedItem: InventoryItem?

    private let gold = EnvoyMenuTheme.gold

    private let columns = [
        GridItem(.adaptive(minimum: 72, maximum: 100), spacing: 10)
    ]

    private var filteredItems: [InventoryItem] {
        if selectedCategory == .all {
            return items
        }

        return items.filter {
            $0.category == selectedCategory
        }
    }

    private var slotCount: Int {
        max(0, capacity - items.count)
    }

    var body: some View {

        ZStack {

            Color.black
                .opacity(0.94)
                .ignoresSafeArea()

            VStack(spacing: 20) {

                header

                currencyBar

                categoryPicker

                EnvoyMenuDivider()

                ScrollView {

                    inventoryGrid

                    if let selectedItem {
                        itemDetails(selectedItem)
                            .padding(.top, 20)
                    }
                }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)

                EnvoyMenuDivider()

                footer
            }
            .padding(24)
            .frame(maxWidth: 720)
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Header

    private var header: some View {

        HStack(spacing: 12) {

            GameIcon(id: "inventory")
                .frame(width: 48, height: 48)

            VStack(alignment: .leading, spacing: 5) {

                Text("INVENTORY")
                    .font(
                        .system(
                            size: 24,
                            weight: .light,
                            design: .serif
                        )
                    )
                    .tracking(4)
                    .foregroundStyle(gold)

                Text("POSSESSIONS OF THE ENVOY")
                    .font(
                        .system(
                            size: 9,
                            design: .monospaced
                        )
                    )
                    .tracking(2)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button(action: onClose) {

                GameIcon(id: "close")
                    .frame(width: 22, height: 22)
                    .frame(width: 44, height: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Close inventory")
        }
    }

    // MARK: - Currency

    private var currencyBar: some View {

        HStack {

            currency(
                title: "COINS",
                amount: coins
            )

            Spacer()

            currency(
                title: "SIGIL",
                amount: sigil
            )
        }
        .padding(12)
        .background(.white.opacity(0.03))
        .overlay {
            Rectangle()
                .strokeBorder(gold.opacity(0.2))
        }
    }

    private func currency(
        title: String,
        amount: Int
    ) -> some View {

        VStack(alignment: .leading, spacing: 4) {

            Text(title)
                .font(
                    .system(
                        size: 9,
                        design: .monospaced
                    )
                )
                .tracking(2)
                .foregroundStyle(.secondary)

            Text(amount.formatted())
                .font(
                    .system(
                        size: 18,
                        design: .serif
                    )
                )
                .foregroundStyle(gold)
                .monospacedDigit()
        }
    }

    // MARK: - Categories

    private var categoryPicker: some View {

        ScrollView(.horizontal) {

            HStack(spacing: 8) {

                ForEach(InventoryCategory.allCases) { category in

                    Button {

                        selectedCategory = category
                        selectedItem = nil

                    } label: {

                        Text(category.rawValue.uppercased())
                            .font(
                                .system(
                                    size: 10,
                                    design: .monospaced
                                )
                            )
                            .tracking(1)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 12)
                            .foregroundStyle(
                                selectedCategory == category
                                    ? Color.black
                                    : gold
                            )
                            .background(
                                selectedCategory == category
                                    ? gold
                                    : gold.opacity(0.06)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    // MARK: - Grid

    private var inventoryGrid: some View {

        LazyVGrid(columns: columns, spacing: 10) {

            ForEach(filteredItems) { item in

                itemSlot(item)
            }

            if selectedCategory == .all {

                ForEach(0..<slotCount, id: \.self) { _ in

                    emptySlot
                }
            }
        }
    }

    private func itemSlot(
        _ item: InventoryItem
    ) -> some View {

        Button {

            selectedItem = item

        } label: {

            ZStack(alignment: .bottomTrailing) {

                Rectangle()
                    .fill(.white.opacity(0.035))

                GameIcon(id: item.iconID)
                    .frame(width: 42, height: 42)
                    .frame(
                        maxWidth: .infinity,
                        maxHeight: .infinity
                    )

                if item.quantity > 1 {

                    Text("\(item.quantity)")
                        .font(
                            .system(
                                size: 11,
                                design: .monospaced
                            )
                        )
                        .foregroundStyle(gold)
                        .padding(6)
                }
            }
            .aspectRatio(1, contentMode: .fit)
            .overlay {

                Rectangle()
                    .strokeBorder(
                        selectedItem?.id == item.id
                            ? gold
                            : gold.opacity(0.25),
                        lineWidth: 1
                    )
            }
        }
        .buttonStyle(GameControlButtonStyle())
        .accessibilityLabel(item.name)
        .accessibilityValue("\(item.quantity)")
    }

    private var emptySlot: some View {

        Rectangle()
            .fill(.white.opacity(0.015))
            .aspectRatio(1, contentMode: .fit)
            .overlay {

                Rectangle()
                    .strokeBorder(
                        gold.opacity(0.12)
                    )
            }
            .accessibilityHidden(true)
    }

    // MARK: - Item Details

    private func itemDetails(
        _ item: InventoryItem
    ) -> some View {

        VStack(alignment: .leading, spacing: 12) {

            HStack(spacing: 16) {

                GameIcon(id: item.iconID)
                    .frame(width: 64, height: 64)

                VStack(alignment: .leading, spacing: 6) {

                    Text(item.name.uppercased())
                        .font(
                            .system(
                                size: 18,
                                design: .serif
                            )
                        )
                        .tracking(2)
                        .foregroundStyle(gold)

                    Text(item.category.rawValue.uppercased())
                        .font(.caption2)
                        .foregroundStyle(.secondary)

                    Text("QUANTITY: \(item.quantity)")
                        .font(.caption2.monospaced())
                        .foregroundStyle(gold)
                }
            }

            Text(item.description)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(.white.opacity(0.025))
        .overlay {

            Rectangle()
                .strokeBorder(gold.opacity(0.25))
        }
    }

    // MARK: - Footer

    private var footer: some View {

        HStack {

            Text("CAPACITY")
                .tracking(2)
                .foregroundStyle(.secondary)

            Spacer()

            Text("\(items.count) / \(capacity)")
                .foregroundStyle(gold)
                .monospacedDigit()
        }
        .font(
            .system(
                size: 11,
                design: .monospaced
            )
        )
    }
}

#Preview {

    InventoryView(
        items: [
            InventoryItem(
                id: "healing_essence",
                name: "Healing Essence",
                description: "Restores the vitality of the Envoy.",
                iconID: "health",
                category: .consumables,
                quantity: 5
            )
        ],
        capacity: 16,
        coins: 1500,
        sigil: 250,
        onClose: {}
    )
}
