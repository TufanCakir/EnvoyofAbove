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
    @State private var selectedID: InventoryItem.ID?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let gold = Color.envoyGold
    private let columns = [
        GridItem(.adaptive(minimum: 76, maximum: 110), spacing: 8)
    ]
    private var filteredItems: [InventoryItem] {
        selectedCategory == .all
            ? items : items.filter { $0.category == selectedCategory }
    }
    private var selectedItem: InventoryItem? {
        filteredItems.first { $0.id == selectedID }
    }
    private var safeCapacity: Int { max(0, capacity) }
    private var emptyCount: Int { max(0, safeCapacity - items.count) }
    private var occupancy: CGFloat {
        safeCapacity > 0
            ? min(1, CGFloat(items.count) / CGFloat(safeCapacity)) : 0
    }
    private var isFull: Bool { items.count >= safeCapacity }

    var body: some View {
        GeometryReader { geometry in
            VStack(spacing: 12) {
                header
                currencyBar
                categoryPicker
                EnvoyMenuDivider()
                if geometry.size.width >= 700 {
                    HStack(alignment: .top, spacing: 16) {
                        gridContent
                        detailPanel.frame(
                            width: min(300, geometry.size.width * 0.34)
                        )
                    }
                } else {
                    VStack(spacing: 12) {
                        gridContent
                        detailPanel.frame(
                            maxHeight: min(190, geometry.size.height * 0.30)
                        )
                    }
                }
                capacityBar
            }
            .padding(16)
            .frame(maxWidth: 1000, maxHeight: .infinity)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background { EnvoyStudioBackground().ignoresSafeArea() }
        .preferredColorScheme(.dark)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { onClose() }
    }

    private var header: some View {
        HStack(spacing: 10) {
            GameIcon(id: "inventory").frame(width: 42, height: 42)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text("INVENTORY")
                    .font(.system(size: 24, weight: .medium, design: .serif))
                    .tracking(3).foregroundStyle(gold)
                    .accessibilityAddTraits(.isHeader)
                Text("POSSESSIONS OF XUAN")
                    .font(.system(size: 9, design: .monospaced))
                    .tracking(1).foregroundStyle(Color.envoyTextSecondary)
            }
            .lineLimit(1).minimumScaleFactor(0.65)
            Spacer(minLength: 4)
            Button(action: onClose) {
                GameIcon(id: "close").frame(width: 22, height: 22)
                    .frame(width: 44, height: 44)
                    .background(Color.envoyElevated)
                    .overlay { Rectangle().strokeBorder(gold.opacity(0.4)) }
            }
            .buttonStyle(GameControlButtonStyle())
            .accessibilityLabel("Close inventory")
        }
    }

    private var currencyBar: some View {
        HStack(spacing: 10) {
            currency(
                "COINS",
                iconID: "coin",
                amount: coins,
                color: .moltenGold
            )

            currency(
                "SIGIL",
                iconID: "sigil",
                amount: sigil,
                color: .arcaneLight
            )
        }
    }

    private func currency(
        _ title: String,
        iconID: String,
        amount: Int,
        color: Color
    ) -> some View {
        HStack(spacing: 12) {
            GameIcon(id: iconID)
                .frame(width: 36, height: 36)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(
                        .system(
                            size: 9,
                            design: .monospaced
                        )
                    )
                    .tracking(2)
                    .foregroundStyle(Color.envoyTextSecondary)

                Text(amount.formatted())
                    .font(
                        .system(
                            size: 19,
                            weight: .medium,
                            design: .serif
                        )
                    )
                    .monospacedDigit()
                    .foregroundStyle(color)
                    .contentTransition(.numericText())
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }

            Spacer(minLength: 0)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.envoySurface)
        .overlay {
            Rectangle()
                .strokeBorder(color.opacity(0.25))
        }
        .accessibilityElement(children: .combine)
    }

    private var categoryPicker: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(InventoryCategory.allCases) { category in
                    let active = selectedCategory == category
                    Button {
                        selectedCategory = category
                        selectedID = nil
                    } label: {
                        Text(category.rawValue.uppercased())
                            .font(
                                .system(
                                    size: 11,
                                    weight: .medium,
                                    design: .serif
                                )
                            )
                            .tracking(1).foregroundStyle(
                                active ? gold : Color.envoyTextSecondary
                            )
                            .padding(.horizontal, 12).frame(minHeight: 44)
                            .background(
                                active ? gold.opacity(0.14) : Color.envoySurface
                            )
                            .overlay {
                                Rectangle().strokeBorder(
                                    gold.opacity(active ? 0.8 : 0.18)
                                )
                            }
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }
        }
        .scrollIndicators(.hidden)
    }

    private var gridContent: some View {
        ScrollView {
            VStack(spacing: 12) {
                if filteredItems.isEmpty {
                    Text(
                        selectedCategory == .all
                            ? "YOUR INVENTORY IS EMPTY"
                            : "NO ITEMS IN THIS CATEGORY"
                    )
                    .font(.system(size: 11, design: .serif)).tracking(1)
                    .foregroundStyle(Color.envoyTextSecondary)
                    .frame(maxWidth: .infinity).padding(.vertical, 16)
                }
                LazyVGrid(columns: columns, spacing: 8) {
                    ForEach(filteredItems) { item in itemSlot(item) }
                    if selectedCategory == .all {
                        ForEach(0..<min(emptyCount, 120), id: \.self) { _ in
                            emptySlot
                        }
                    }
                }
                if selectedCategory == .all && emptyCount > 120 {
                    Text("+ \(emptyCount - 120) empty slots")
                        .font(.caption).foregroundStyle(
                            Color.envoyTextSecondary
                        )
                }
            }
            .padding(2)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func itemSlot(_ item: InventoryItem) -> some View {
        let active = selectedID == item.id
        return Button {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.15)) {
                selectedID = item.id
            }
        } label: {
            ZStack(alignment: .bottomTrailing) {
                Rectangle().fill(
                    active ? Color.envoyElevated : Color.envoySurface
                )
                GameIcon(id: item.iconID).frame(width: 44, height: 44)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .accessibilityHidden(true)
                Text("×\(item.quantity)")
                    .font(
                        .system(size: 10, weight: .medium, design: .monospaced)
                    )
                    .foregroundStyle(gold).padding(4)
                    .background(Color.envoyVoid.opacity(0.9)).padding(4)
            }
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                Rectangle().strokeBorder(gold.opacity(active ? 0.9 : 0.22))
            }
            .overlay {
                if active {
                    EnvoyMenuCorners().stroke(gold, lineWidth: 1.5)
                        .allowsHitTesting(false)
                }
            }
        }
        .buttonStyle(GameControlButtonStyle())
        .accessibilityLabel(item.name)
        .accessibilityValue("Quantity: \(item.quantity)")
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private var emptySlot: some View {
        Rectangle().fill(Color.envoyVoid.opacity(0.55))
            .aspectRatio(1, contentMode: .fit)
            .overlay { Rectangle().strokeBorder(gold.opacity(0.12)) }
            .overlay {
                Rectangle().strokeBorder(gold.opacity(0.12)).frame(
                    width: 8,
                    height: 8
                )
                .rotationEffect(.degrees(45))
            }
            .accessibilityHidden(true)
    }

    private var detailPanel: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("ARTIFACT DETAILS").font(.system(size: 10, design: .serif))
                    .tracking(2).foregroundStyle(gold)
                EnvoyMenuDivider()
                if let item = selectedItem {
                    HStack(spacing: 12) {
                        GameIcon(id: item.iconID).frame(width: 52, height: 52)
                            .accessibilityHidden(true)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.name.uppercased()).font(
                                .system(.headline, design: .serif)
                            )
                            .foregroundStyle(gold)
                            Text(item.category.rawValue.uppercased())
                                .font(.caption2).foregroundStyle(
                                    Color.envoyTextSecondary
                                )
                            Text("QUANTITY: \(item.quantity)").font(
                                .caption.monospaced()
                            )
                            .foregroundStyle(gold)
                        }
                    }
                    Text(item.description).font(
                        .system(.subheadline, design: .serif)
                    )
                    .foregroundStyle(Color.envoyTextPrimary).fixedSize(
                        horizontal: false,
                        vertical: true
                    )
                } else {
                    Text("Select an artifact to reveal its properties.")
                        .font(.system(.subheadline, design: .serif))
                        .foregroundStyle(Color.envoyTextSecondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading).padding(12)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Color.envoySurface)
        .overlay {
            Rectangle().strokeBorder(gold.opacity(0.25)).allowsHitTesting(false)
        }
    }

    private var capacityBar: some View {
        VStack(spacing: 6) {
            HStack {
                Text(isFull ? "INVENTORY FULL" : "CAPACITY")
                    .tracking(2).foregroundStyle(
                        isFull ? Color.envoyWarning : Color.envoyTextSecondary
                    )
                Spacer()
                Text("\(items.count) / \(safeCapacity)").monospacedDigit()
                    .foregroundStyle(gold)
            }
            .font(.system(size: 10, design: .monospaced))
            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Rectangle().fill(Color.envoyVoid)
                    Rectangle().fill(isFull ? Color.envoyWarning : gold)
                        .frame(width: max(0, geometry.size.width * occupancy))
                }
                .overlay { Rectangle().strokeBorder(gold.opacity(0.4)) }
            }
            .frame(height: 7)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Inventory capacity")
        .accessibilityValue("\(items.count) of \(safeCapacity) slots used")
    }
}

#Preview {
    InventoryView(
        items: [
            InventoryItem(
                id: "healing_essence",
                name: "Healing Essence",
                description: "Restores the vitality of Xuan.",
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
