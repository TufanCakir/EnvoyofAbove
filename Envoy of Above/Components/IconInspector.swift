//
//  IconInspector.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

struct IconInspector: View {
    @Bindable var editor: IconEditor
    @State private var tab = 0
    private let tabNames = ["PAINT", "TRANSFORM", "LAYERS", "CANVAS"]
    private let tabSymbols = [
        "paintpalette", "move.3d", "square.3.layers.3d", "square.dashed",
    ]
    private var validLayer: Bool {
        editor.icon.layers.indices.contains(editor.layer)
    }

    private func binding<T>(_ key: ReferenceWritableKeyPath<IconEditor, T>)
        -> Binding<T>
    {
        Binding(
            get: { editor[keyPath: key] },
            set: { value in
                editor.edit { editor[keyPath: key] = value }
            }
        )
    }
    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 6) {
                ForEach(0..<4) { index in
                    Button {
                        tab = index
                    } label: {
                        VStack(spacing: 5) {
                            Image(systemName: tabSymbols[index])
                                .font(.system(size: 15))
                            Text(tabNames[index])
                                .font(
                                    .system(
                                        size: 9,
                                        weight: .medium,
                                        design: .monospaced
                                    )
                                )
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        .foregroundStyle(
                            tab == index
                                ? Color.envoyGoldLight
                                : Color.envoyTextSecondary
                        )
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(
                            tab == index
                                ? Color.envoyElevated : Color.envoySurface
                        )
                        .overlay {
                            Rectangle().strokeBorder(
                                Color.envoyGold.opacity(
                                    tab == index ? 0.8 : 0.2
                                )
                            )
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(tab == index ? .isSelected : [])
                }
            }
            EnvoyMenuDivider()
            ScrollView {
                VStack(spacing: 12) {
                    switch tab {
                    case 0: paint
                    case 1: transform
                    case 2: layers
                    default: document
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.envoySurface)
                .overlay {
                    Rectangle().strokeBorder(Color.envoyGold.opacity(0.2))
                        .allowsHitTesting(false)
                }
                .padding(.bottom)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .font(.subheadline)
        .foregroundStyle(Color.envoyTextPrimary)
        .tint(Color.envoyGold)
    }
    private var paint: some View {
        VStack(spacing: 10) {
            HStack {
                IconCanvas(
                    icon: VectorIcon(layers: [
                        IconLayer(shapes: [
                            IconShape(
                                tool: .circle,
                                points: [
                                    CGPoint(x: 3, y: 3), CGPoint(x: 61, y: 61),
                                ],
                                paint: editor.paint
                            )
                        ])
                    ])
                )
                .frame(width: 34, height: 34)
                .accessibilityHidden(true)
                Picker("Material", selection: binding(\.paint.material)) {
                    ForEach(IconMaterial.allCases, id: \.self) { material in
                        Text(material.rawValue.capitalized).tag(material)
                    }
                }
                Spacer()
                Toggle("Fill", isOn: binding(\.paint.filled)).fixedSize()
            }
            if editor.paint.material == .hellfire {
                Picker("Material Lab", selection: binding(\.paint.look)) {
                    ForEach(ArtworkLook.allCases, id: \.rawValue) { look in
                        Text(look.rawValue).tag(look.rawValue)
                    }
                }
            }
            if [.solid, .linear, .radial].contains(editor.paint.material) {
                HexField(title: "Fill", hex: binding(\.paint.fill))
            }
            if [.linear, .radial].contains(editor.paint.material) {
                HexField(title: "End", hex: binding(\.paint.end))
            }
            HexField(title: "Stroke", hex: binding(\.paint.stroke))
            slider("Width", binding(\.paint.width), 0...12)
            slider("Opacity", binding(\.paint.opacity), 0...1)
        }
    }
    private func slider(
        _ label: LocalizedStringKey,
        _ value: Binding<Double>,
        _ range: ClosedRange<Double>
    ) -> some View {
        HStack {
            Text(label).foregroundStyle(Color.envoyTextSecondary)
            Slider(value: value, in: range, onEditingChanged: editor.sliding)
                .tint(Color.envoyGold)
            Text(
                value.wrappedValue,
                format: .number.precision(.fractionLength(2))
            )
            .monospacedDigit()
            .foregroundStyle(Color.envoyGoldLight)
            .frame(minWidth: 42, alignment: .trailing)
        }
    }
    private func shapeValue<T>(
        _ key: WritableKeyPath<IconShape, T>,
        _ fallback: T
    ) -> Binding<T> {
        Binding(
            get: { editor.selection?[keyPath: key] ?? fallback },
            set: { value in
                guard validLayer, let index = editor.index,
                    editor.icon.layers[editor.layer].shapes.indices.contains(
                        index
                    )
                else { return }
                editor.edit {
                    editor.icon.layers[editor.layer].shapes[index][
                        keyPath: key
                    ] = value
                }
            }
        )
    }
    @ViewBuilder private var transform: some View {
        if editor.selection != nil {
            slider("Scale", shapeValue(\.scale, 1), 0.05...5)
            slider("Angle", shapeValue(\.angle, 0), -180...180)
            Toggle("Flip horizontally", isOn: shapeValue(\.flipX, false))
            Toggle("Flip vertically", isOn: shapeValue(\.flipY, false))
            Button("Delete shape", role: .destructive) {
                if validLayer, let index = editor.index,
                    editor.icon.layers[editor.layer].shapes.indices.contains(
                        index
                    )
                {
                    editor.edit {
                        editor.icon.layers[editor.layer].shapes.remove(
                            at: index
                        )
                    }
                    editor.selected = nil
                }
            }
        } else {
            Text("Select a shape on the canvas or in Layers.")
        }
    }
    private var layers: some View {
        VStack {
            HStack {
                Button("Add layer", systemImage: "plus") {
                    editor.edit {
                        editor.icon.layers.append(
                            IconLayer(
                                name: "Layer \(editor.icon.layers.count + 1)"
                            )
                        )
                        editor.layer = editor.icon.layers.count - 1
                        editor.selected = nil
                    }
                }
                .disabled(editor.icon.layers.count >= 128)
                Spacer()
                Button("Delete layer", systemImage: "trash", role: .destructive)
                {
                    editor.edit {
                        guard validLayer, editor.icon.layers.count > 1 else {
                            return
                        }
                        editor.icon.layers.remove(at: editor.layer)
                        editor.layer = max(0, editor.layer - 1)
                        editor.selected = nil
                    }
                }
                .disabled(!validLayer || editor.icon.layers.count <= 1)
            }
            ForEach(
                Array(editor.icon.layers.enumerated().reversed()),
                id: \.element.id
            ) { i, layer in
                HStack {
                    Button(
                        layer.name,
                        systemImage: i == editor.layer
                            ? "checkmark.circle.fill" : "circle"
                    ) {
                        editor.layer = i
                        editor.selected = nil
                    }
                    .labelStyle(.titleAndIcon)
                    .lineLimit(1)
                    Spacer()
                    Button(
                        "Visibility",
                        systemImage: layer.visible ? "eye" : "eye.slash"
                    ) {
                        guard editor.icon.layers.indices.contains(i) else {
                            return
                        }
                        editor.edit { editor.icon.layers[i].visible.toggle() }
                        editor.selected = nil
                    }
                    Button("Raise", systemImage: "arrow.up") { move(i, 1) }
                        .disabled(i == editor.icon.layers.count - 1)
                    Button("Lower", systemImage: "arrow.down") { move(i, -1) }
                        .disabled(i == 0)
                }
                .labelStyle(.iconOnly)
            }
            if validLayer {
                slider(
                    "Layer opacity",
                    Binding(
                        get: {
                            validLayer
                                ? editor.icon.layers[editor.layer].opacity : 1
                        },
                        set: { value in
                            editor.edit {
                                guard validLayer else { return }
                                editor.icon.layers[editor.layer].opacity = value
                            }
                        }
                    ),
                    0...1
                )
                ForEach(editor.icon.layers[editor.layer].shapes.reversed()) {
                    shape in
                    HStack {
                        Button(
                            shape.tool.rawValue.capitalized,
                            systemImage: shape.tool.symbol
                        ) {
                            editor.tool = .select
                            editor.selected = shape.id
                        }
                        .foregroundStyle(
                            editor.selected == shape.id
                                ? EnvoyMenuTheme.gold : .white
                        )
                        Spacer()
                        Button(
                            "Visibility",
                            systemImage: shape.visible ? "eye" : "eye.slash"
                        ) {
                            if validLayer,
                                let i = editor.icon.layers[editor.layer].shapes
                                    .firstIndex(where: { $0.id == shape.id })
                            {
                                editor.edit {
                                    editor.icon.layers[editor.layer].shapes[i]
                                        .visible.toggle()
                                }
                            }
                        }
                        .labelStyle(.iconOnly)
                    }
                }
            }
        }
        .buttonStyle(.borderless)
    }
    private func move(_ index: Int, _ delta: Int) {
        guard editor.icon.layers.indices.contains(index),
            editor.icon.layers.indices.contains(index + delta)
        else { return }
        editor.edit {
            editor.icon.layers.swapAt(index, index + delta)
            editor.layer = index + delta
            editor.selected = nil
        }
    }
    private var document: some View {
        VStack {
            TextField("Name", text: binding(\.icon.name))
            TextField("ID", text: binding(\.icon.id))
                .textInputAutocapitalization(.never)
            Picker("Pixels", selection: binding(\.icon.size)) {
                ForEach(
                    Array(Set(VectorIcon.sizes + [editor.icon.size])).sorted(),
                    id: \.self
                ) { size in
                    Text("\(size) × \(size)").tag(size)
                }
            }
            Stepper(
                "Size · \(editor.icon.size) px",
                value: binding(\.icon.size),
                in: 1...2048
            )
            Toggle("Grid", isOn: $editor.grid)
            Toggle("Snap to grid", isOn: $editor.snap)
        }
        .textFieldStyle(.roundedBorder)
    }
}
private struct HexField: View {
    let title: LocalizedStringKey
    @Binding var hex: String
    @State private var draft = ""
    @Environment(\.self) private var environment
    var body: some View {
        HStack {
            ColorPicker(
                title,
                selection: Binding(
                    get: { IconPaint.color(hex) },
                    set: { value in
                        let color = value.resolve(in: environment)
                        func byte(_ component: Float) -> Int {
                            component.isFinite
                                ? Int(
                                    (min(1, max(0, component)) * 255).rounded()
                                ) : 0
                        }
                        hex = String(
                            format: "#%02X%02X%02X",
                            byte(color.red),
                            byte(color.green),
                            byte(color.blue)
                        )
                    }
                ),
                supportsOpacity: false
            )
            TextField("#RRGGBB", text: $draft)
                .textFieldStyle(.roundedBorder)
                .frame(width: 112)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.characters)
                .onChange(of: hex, initial: true) { _, value in draft = value }
                .onChange(of: draft) { _, value in
                    let digits =
                        value.hasPrefix("#") ? String(value.dropFirst()) : value
                    if digits.count == 6
                        && digits.utf8.allSatisfy({
                            (48...57).contains($0) || (65...70).contains($0)
                                || (97...102).contains($0)
                        })
                    {
                        hex = "#" + digits.uppercased()
                    }
                }
                .onSubmit { draft = hex }
        }
    }
}
