//
//  IconStudio.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI
import UniformTypeIdentifiers

private struct IconFile: FileDocument {
    static var readableContentTypes: [UTType] { [.json, .png] }
    let data: Data

    init(data: Data) { self.data = data }

    init(configuration: ReadConfiguration) throws {
        guard let data = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        self.data = data
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct IconStudio: View {
    @Environment(\.dismiss) private var dismiss
    @State private var editor = IconEditor()
    @State private var importing = false
    @State private var exporting = false
    @State private var file: IconFile?
    @State private var type = UTType.json
    @State private var errorText: String?
    private let library = [
        "joystick-base", "joystick-knob", "attack", "heavy-attack", "defense",
        "dodge", "magic", "interact", "card", "sigil", "coin", "health",
        "energy", "experience", "inventory", "crown", "pause", "settings",
        "close",
    ]

    var body: some View {
        VStack(spacing: 10) {
            header
            tools
            GeometryReader { proxy in
                let landscape = proxy.size.width > proxy.size.height
                let layout =
                    landscape
                    ? AnyLayout(HStackLayout(spacing: 14))
                    : AnyLayout(VStackLayout(spacing: 14))
                let side =
                    landscape
                    ? min(proxy.size.height, proxy.size.width * 0.53)
                    : min(proxy.size.width, proxy.size.height * 0.59)
                layout {
                    IconWorkspace(editor: editor).frame(
                        width: side,
                        height: side
                    )
                    IconInspector(editor: editor)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .padding(12)
        .background { EnvoyStudioBackground() }
        .tint(EnvoyMenuTheme.gold)
        .preferredColorScheme(.dark)
        .presentationContentInteraction(.scrolls)
        .fileImporter(isPresented: $importing, allowedContentTypes: [.json]) {
            result in
            do {
                let url = try result.get()
                let scoped = url.startAccessingSecurityScopedResource()
                defer {
                    if scoped { url.stopAccessingSecurityScopedResource() }
                }
                let data = try Data(contentsOf: url, options: .mappedIfSafe)
                let icon = try VectorIconRenderer.shared.decode(data)
                editor.edit { editor.replace(icon) }
            } catch { errorText = error.localizedDescription }
        }
        .fileExporter(
            isPresented: $exporting,
            document: file,
            contentType: type,
            defaultFilename: editor.icon.name
        ) { result in
            if case .failure(let error) = result {
                errorText = error.localizedDescription
            }
        }
        .alert(
            "Icon Studio",
            isPresented: Binding(
                get: { errorText != nil },
                set: { _ in errorText = nil }
            )
        ) {
            Button("OK") { errorText = nil }
        } message: {
            Text(errorText ?? "")
        }
    }

    private var header: some View {
        HStack(spacing: 14) {
            Button("Return", systemImage: "chevron.left") { dismiss() }
            Text("ICON STUDIO")
                .font(.system(.headline, design: .serif))
                .tracking(2)
                .foregroundStyle(EnvoyMenuTheme.gold)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
            Spacer()
            Button("Undo", systemImage: "arrow.uturn.backward") {
                editor.undo()
            }
            .disabled(editor.undoStack.isEmpty)
            Button("Redo", systemImage: "arrow.uturn.forward") { editor.redo() }
                .disabled(editor.redoStack.isEmpty)
            Menu("Files", systemImage: "ellipsis.circle") {
                Button("New icon") {
                    editor.edit { editor.replace(VectorIcon()) }
                }
                Menu("Game icons") {
                    ForEach(library, id: \.self) { id in
                        Button(
                            id.replacingOccurrences(of: "-", with: " ")
                                .capitalized
                        ) {
                            do {
                                let icon = try VectorIconRenderer.shared.load(
                                    id
                                )
                                editor.edit { editor.replace(icon) }
                            } catch { errorText = error.localizedDescription }
                        }
                    }
                }
                Button("Import JSON") { importing = true }
                Button("Export JSON") { export(.json) }
                Button("Export PNG") { export(.png) }
            }
        }
        .labelStyle(.iconOnly)
        .font(.title3)
    }

    private var tools: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 6) {
                ForEach(IconTool.allCases, id: \.self) { tool in
                    Button(tool.rawValue.capitalized, systemImage: tool.symbol)
                    {
                        editor.tool = tool
                        editor.panning = false
                        if tool != .select { editor.selected = nil }
                    }
                    .frame(width: 38, height: 38)
                    .background(
                        editor.tool == tool && !editor.panning
                            ? EnvoyMenuTheme.gold.opacity(0.22) : .clear,
                        in: RoundedRectangle(cornerRadius: 8)
                    )
                    .help(tool.rawValue.capitalized)
                    if tool == .polygon && editor.tool == .polygon {
                        Picker("Sides", selection: $editor.sides) {
                            ForEach(3...16, id: \.self) {
                                Text("\($0)").tag($0)
                            }
                        }
                    }
                }
                Button("Pan", systemImage: "hand.draw") {
                    editor.panning.toggle()
                }
                .foregroundStyle(
                    editor.panning ? Color.white : EnvoyMenuTheme.gold
                )
                Button(
                    "Reset zoom",
                    systemImage: "arrow.down.right.and.arrow.up.left"
                ) {
                    editor.pan = .zero
                    editor.zoom = 1
                }
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
            .font(.title3)
        }
        .scrollIndicators(.hidden)
    }

    private func export(_ format: UTType) {
        do {
            let icon = try editor.icon.validated()
            let data: Data
            if format == .png {
                guard
                    let png = try VectorIconRenderer.shared.rasterize(icon)
                        .pngData()
                else {
                    throw CocoaError(.fileWriteUnknown)
                }
                data = png
            } else {
                let encoder = JSONEncoder()
                encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
                data = try encoder.encode(icon)
            }
            type = format
            file = IconFile(data: data)
            exporting = true
        } catch { errorText = error.localizedDescription }
    }
}

#Preview {
    IconStudio()
}
