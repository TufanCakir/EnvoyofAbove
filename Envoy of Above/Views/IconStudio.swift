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
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var editor = IconEditor()
    @State private var importing = false
    @State private var exporting = false
    @State private var file: IconFile?
    @State private var type = UTType.json
    @State private var errorText: String?
    @State private var showLibrary = false
    @State private var confirmNew = false
    @State private var search = ""
    private let gold = EnvoyMenuTheme.gold
    private let library = [
        "joystick-base", "joystick-knob", "attack", "heavy-attack", "defense",
        "dodge", "magic", "interact", "card", "sigil", "coin", "health",
        "energy", "experience", "inventory", "crown", "pause", "settings",
        "close",
    ]

    var body: some View {
        VStack(spacing: 10) {
            header
            EnvoyMenuDivider()
            tools
            GeometryReader { proxy in
                let wide =
                    proxy.size.width >= 650
                    && !dynamicTypeSize.isAccessibilitySize
                let side = max(
                    0,
                    wide
                        ? min(proxy.size.height - 44, proxy.size.width * 0.53)
                        : min(proxy.size.width, proxy.size.height * 0.52)
                )
                let layout =
                    wide
                    ? AnyLayout(HStackLayout(alignment: .top, spacing: 12))
                    : AnyLayout(VStackLayout(spacing: 10))
                layout {
                    VStack(spacing: 5) {
                        HStack {
                            Text("VECTOR CANVAS")
                            Spacer()
                            Text("\(editor.icon.size) × \(editor.icon.size)")
                        }
                        .font(.caption2.monospaced())
                        .foregroundStyle(gold)
                        IconWorkspace(editor: editor)
                            .frame(width: side, height: side)
                            .clipped()
                            .overlay {
                                Rectangle().strokeBorder(gold.opacity(0.35))
                                    .allowsHitTesting(false)
                            }
                        HStack {
                            Text(editor.icon.name).lineLimit(1)
                            Spacer()
                            Text(
                                "\(Double(editor.zoom), format: .percent.precision(.fractionLength(0)))"
                            )
                        }
                        .font(.caption2.monospaced())
                        .foregroundStyle(Color.envoyTextSecondary)
                    }
                    .frame(width: side)
                    IconInspector(editor: editor)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            HStack(spacing: 8) {
                Button("EXPORT JSON") { export(.json) }
                    .buttonStyle(EnvoyMenuButtonStyle())
                Button("EXPORT PNG") { export(.png) }
                    .buttonStyle(EnvoyMenuButtonStyle())
            }
            .disabled(exporting)
            Text("POWERED BY ENVOY ENGINE")
                .font(.caption2.monospaced()).tracking(2)
                .foregroundStyle(Color.envoyTextSecondary)
        }
        .padding(12)
        .background { EnvoyStudioBackground() }
        .tint(gold)
        .preferredColorScheme(.dark)
        .presentationContentInteraction(.scrolls)
        .sheet(isPresented: $showLibrary) { libraryView }
        .confirmationDialog(
            "Create a new icon?",
            isPresented: $confirmNew,
            titleVisibility: .visible
        ) {
            Button("New Icon") { editor.edit { editor.replace(VectorIcon()) } }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The current icon will be replaced. You can undo this change.")
        }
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
                    .validated()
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
            file = nil
        }
        .alert(
            "Icon Studio",
            isPresented: Binding(
                get: { errorText != nil },
                set: { if !$0 { errorText = nil } }
            )
        ) {
            Button("OK") { errorText = nil }
        } message: {
            Text(errorText ?? "")
        }
    }

    private var header: some View {
        HStack(spacing: 6) {
            studioButton("Return", symbol: "chevron.left") { dismiss() }
            VStack(alignment: .leading, spacing: 3) {
                Text("ICON STUDIO").font(.system(.headline, design: .serif))
                    .tracking(2)
                Text("VECTOR TECHNOLOGY").font(.caption2.monospaced())
                    .foregroundStyle(Color.envoyTextSecondary)
            }
            .foregroundStyle(gold).lineLimit(1).minimumScaleFactor(0.65)
            Spacer(minLength: 0)
            studioButton("Undo", symbol: "arrow.uturn.backward") {
                editor.undo()
            }
            .disabled(editor.undoStack.isEmpty).opacity(
                editor.undoStack.isEmpty ? 0.35 : 1
            )
            studioButton("Redo", symbol: "arrow.uturn.forward") {
                editor.redo()
            }
            .disabled(editor.redoStack.isEmpty).opacity(
                editor.redoStack.isEmpty ? 0.35 : 1
            )
            Menu {
                Button("New Icon", systemImage: "plus") { confirmNew = true }
                Button("Game Icons", systemImage: "square.grid.2x2") {
                    search = ""
                    showLibrary = true
                }
                Button("Import JSON", systemImage: "square.and.arrow.down") {
                    importing = true
                }
                Button("Export JSON") { export(.json) }
                Button("Export PNG") { export(.png) }
            } label: {
                toolFace("folder", selected: false)
            }
            .accessibilityLabel("Files")
        }
    }

    private var tools: some View {
        VStack(spacing: 6) {
            ScrollView(.horizontal) {
                HStack(spacing: 5) {
                    ForEach(IconTool.allCases, id: \.self) { tool in
                        studioButton(
                            tool.rawValue.capitalized,
                            symbol: tool.symbol,
                            selected: editor.tool == tool && !editor.panning
                        ) {
                            editor.tool = tool
                            editor.panning = false
                            if tool != .select { editor.selected = nil }
                        }
                    }
                    studioButton(
                        "Pan",
                        symbol: "hand.draw",
                        selected: editor.panning
                    ) { editor.panning.toggle() }
                    studioButton(
                        "Reset Zoom",
                        symbol: "arrow.down.right.and.arrow.up.left"
                    ) {
                        editor.pan = .zero
                        editor.zoom = 1
                    }
                }
            }.scrollIndicators(.hidden)
            HStack {
                Text(editor.panning ? "PAN" : editor.tool.rawValue.uppercased())
                    .font(.caption.monospaced()).foregroundStyle(gold)
                Spacer()
                if editor.tool == .polygon && !editor.panning {
                    Stepper(
                        "SIDES: \(editor.sides)",
                        value: $editor.sides,
                        in: 3...16
                    )
                    .font(.caption.monospaced()).fixedSize()
                }
            }
        }
    }

    private func studioButton(
        _ title: String,
        symbol: String,
        selected: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) { toolFace(symbol, selected: selected) }
            .buttonStyle(.plain).accessibilityLabel(title)
            .accessibilityAddTraits(selected ? .isSelected : [])
            .help(title)
    }

    private func toolFace(_ symbol: String, selected: Bool) -> some View {
        Image(systemName: symbol).font(.system(size: 17, weight: .medium))
            .foregroundStyle(gold).frame(width: 44, height: 44)
            .background(selected ? Color.envoyElevated : Color.envoySurface)
            .overlay {
                Rectangle().strokeBorder(gold.opacity(selected ? 1 : 0.22))
            }
            .contentShape(Rectangle())
    }

    private var libraryView: some View {
        VStack(spacing: 14) {
            HStack {
                Text("GAME ICONS").font(.system(.headline, design: .serif))
                    .tracking(3)
                Spacer()
                studioButton("Close Library", symbol: "xmark") {
                    showLibrary = false
                }
            }.foregroundStyle(gold)
            TextField("Search icons", text: $search)
                .padding(12).background(Color.envoySurface)
                .overlay { Rectangle().strokeBorder(gold.opacity(0.3)) }
            ScrollView {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 96), spacing: 8)],
                    spacing: 8
                ) {
                    ForEach(
                        library.filter {
                            search.isEmpty
                                || $0.replacingOccurrences(of: "-", with: " ")
                                    .localizedStandardContains(search)
                        },
                        id: \.self
                    ) { id in
                        Button {
                            do {
                                let icon = try VectorIconRenderer.shared.load(
                                    id
                                )
                                editor.edit { editor.replace(icon) }
                                showLibrary = false
                            } catch {
                                showLibrary = false
                                errorText = error.localizedDescription
                            }
                        } label: {
                            VStack(spacing: 8) {
                                GameIcon(id: id).frame(width: 52, height: 52)
                                Text(
                                    id.replacingOccurrences(of: "-", with: " ")
                                        .capitalized
                                )
                                .font(.caption).multilineTextAlignment(.center)
                            }.foregroundStyle(gold).frame(maxWidth: .infinity)
                                .frame(minHeight: 100)
                                .background(Color.envoySurface)
                                .overlay {
                                    Rectangle().strokeBorder(gold.opacity(0.25))
                                }
                        }.buttonStyle(.plain)
                    }
                }
            }
        }.padding(16).background { EnvoyStudioBackground() }
    }

    private func export(_ format: UTType) {
        guard !exporting else { return }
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

#Preview { IconStudio() }
