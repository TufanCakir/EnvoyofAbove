//
//  PrinceFigure.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 17.12.26.
//

import SwiftUI
import UniformTypeIdentifiers

struct PrinceFigure: View {
    var portrait = false
    var thinking = false
    var animated = true
    var artwork: PlayerArtwork?
    var metalEnabled = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var phase
    var body: some View {
        let still = reduceMotion || !animated
        let drawing = (artwork ?? PrinceAppearance.shared.current).map {
            PrinceDrawing($0)
        }
        TimelineView(
            .animation(
                minimumInterval: 1.0 / 24,
                paused: still || phase != .active
            )
        ) { tick in
            let time = still ? 0 : tick.date.timeIntervalSinceReferenceDate
            let canvas = Canvas { context, size in
                guard size.width.isFinite, size.height.isFinite, size.width > 0,
                    size.height > 0
                else { return }
                drawing?.draw(
                    in: context,
                    size: size,
                    portrait: portrait,
                    thinking: thinking,
                    time: time
                )
            }
            .clipped()
            if metalEnabled {
                canvas.colorEffect(ShaderLibrary.royalFinish())
            } else {
                canvas
            }
        }
        .aspectRatio(portrait ? 1.2 : 2.0 / 3.0, contentMode: .fit)
        .accessibilityLabel("Yarma, Kronprinz")
    }
}
struct PrinceStudio: View {
    private let gold = EnvoyMenuTheme.gold
    @State private var activeSection: StudioSection = .appearance
    private enum StudioSection: String, CaseIterable {
        case appearance = "APPEARANCE"
        case equipment = "EQUIPMENT"
        case materials = "MATERIALS"
        case export = "EXPORT"
        var icon: String {
            switch self {
            case .appearance: "person.crop.rectangle"
            case .equipment: "shield"
            case .materials: "paintpalette"
            case .export: "square.and.arrow.up"
            }
        }
    }
    @Environment(\.self) private var environment
    @State private var animated = true
    @State private var metalEnabled = true
    @State private var zoom: CGFloat = 1
    @State private var materialSearch = ""
    @State private var confirmDiscard = false
    @State private var confirmRestore = false
    @State private var hasChanges = false
    @Environment(\.dismiss) private var dismiss
    @State private var draft = PrinceAppearance.shared.current
    @State private var portrait = false
    @State private var thinking = false
    @State private var importing = false
    @State private var exporting = false
    @State private var document: PrinceFile?
    @State private var format = UTType.json
    @State private var failure: String?
    var body: some View {
        GeometryReader { proxy in
            let wide =
                proxy.size.width > proxy.size.height || proxy.size.width >= 750
            VStack(spacing: 0) {
                studioHeader
                Rectangle()
                    .fill(gold.opacity(0.3))
                    .frame(height: 1)
                if let artwork = Binding($draft) {
                    if wide {
                        HStack(spacing: 0) {
                            characterPreview(artwork.wrappedValue)
                                .frame(width: proxy.size.width * 0.46)
                            Rectangle()
                                .fill(gold.opacity(0.2))
                                .frame(width: 1)
                            controls(artwork)
                        }
                    } else {
                        VStack(spacing: 0) {
                            characterPreview(artwork.wrappedValue)
                                .frame(height: max(1, proxy.size.height * 0.43))
                            controls(artwork)
                        }
                    }
                } else {
                    ContentUnavailableView(
                        "Charakter nicht verfügbar",
                        systemImage: "person.crop.circle.badge.exclamationmark"
                    )
                    .frame(maxHeight: .infinity)
                    .overlay(alignment: .bottom) {
                        Button("IMPORT JSON") { importing = true }.padding()
                    }
                }
                studioFooter
            }
        }
        .background {
            EnvoyStudioBackground()
                .ignoresSafeArea()
        }
        .fileImporter(
            isPresented: $importing,
            allowedContentTypes: [.json]
        ) { result in
            do {
                let url = try result.get()
                let access = url.startAccessingSecurityScopedResource()
                defer {
                    if access {
                        url.stopAccessingSecurityScopedResource()
                    }
                }
                draft = try PlayerArtwork.studioArtwork(
                    Data(contentsOf: url, options: .mappedIfSafe),
                    base: PrinceAppearance.shared.original
                )
                hasChanges = true
            } catch {
                failure = error.localizedDescription
            }
        }
        .fileExporter(
            isPresented: $exporting,
            document: document,
            contentType: format,
            defaultFilename: format == .json
                ? "player"
                : (portrait ? "Yarma-Portrait" : "Yarma")
        ) { result in
            if case .failure(let error) = result {
                failure = error.localizedDescription
            }
            document = nil
        }
        .alert(
            "Dateifehler",
            isPresented: Binding(
                get: { failure != nil },
                set: { if !$0 { failure = nil } }
            )
        ) {
            Button("OK") {
                failure = nil
            }
        } message: {
            Text(verbatim: failure ?? "")
        }
        .interactiveDismissDisabled(hasChanges)
        .confirmationDialog(
            "Änderungen verwerfen?",
            isPresented: $confirmDiscard,
            titleVisibility: .visible
        ) {
            Button("Verwerfen", role: .destructive) { dismiss() }
            Button("Abbrechen", role: .cancel) {}
        }
        .confirmationDialog(
            "Original wiederherstellen?",
            isPresented: $confirmRestore,
            titleVisibility: .visible
        ) {
            Button("Wiederherstellen", role: .destructive) {
                draft = PrinceAppearance.shared.original
                hasChanges = true
            }
            Button("Abbrechen", role: .cancel) {}
        }
        .tint(gold)
        .preferredColorScheme(.dark)
    }
    private func characterPreview(
        _ artwork: PlayerArtwork
    ) -> some View {
        ZStack {
            RadialGradient(
                colors: [
                    Color(red: 0.25, green: 0.06, blue: 0.10),
                    .clear,
                ],
                center: .center,
                startRadius: 10,
                endRadius: 220
            )
            Circle()
                .strokeBorder(gold.opacity(0.15), lineWidth: 1)
                .padding(40)
            Circle()
                .strokeBorder(gold.opacity(0.07), lineWidth: 1)
                .padding(28)
            PrinceFigure(
                portrait: portrait,
                thinking: thinking,
                animated: animated,
                artwork: artwork,
                metalEnabled: metalEnabled
            )
            .scaleEffect(zoom)
            .padding(20)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            VStack {
                HStack {
                    Text("01")
                        .font(
                            .system(
                                size: 10,
                                design: .monospaced
                            )
                        )
                    Spacer()
                    Text("ROYAL FORM")
                        .font(
                            .system(
                                size: 9,
                                design: .monospaced
                            )
                        )
                        .tracking(2)
                }
                .foregroundStyle(gold.opacity(0.6))
                Spacer()
                Text("THE CROWN PRINCE")
                    .font(
                        .system(
                            size: 11,
                            weight: .medium,
                            design: .serif
                        )
                    )
                    .tracking(4)
                    .foregroundStyle(gold)
            }
            .padding(16)
            .allowsHitTesting(false)
        }
        .clipped()
    }
    private var studioHeader: some View {
        HStack(spacing: 16) {
            Button {
                if hasChanges { confirmDiscard = true } else { dismiss() }
            } label: {
                GameIcon(id: "close")
                    .frame(width: 22, height: 22)
                    .frame(width: 44, height: 44)
                    .background(.black.opacity(0.4))
                    .overlay {
                        Rectangle()
                            .strokeBorder(gold.opacity(0.4))
                    }
            }
            .buttonStyle(PrinceStudioButtonStyle())
            .accessibilityLabel("Schließen")
            Spacer()
            VStack(spacing: 5) {
                Text("YARMA")
                    .font(
                        .system(
                            size: 23,
                            weight: .semibold,
                            design: .serif
                        )
                    )
                    .tracking(6)
                    .foregroundStyle(gold)
                Text("CHARACTER STUDIO")
                    .font(
                        .system(
                            size: 9,
                            design: .monospaced
                        )
                    )
                    .tracking(3)
                    .foregroundStyle(gold.opacity(0.5))
            }
            Spacer()
            Button {
                guard let draft else { return }
                do {
                    try PrinceAppearance.shared.apply(draft)
                    hasChanges = false
                    dismiss()
                } catch {
                    failure = error.localizedDescription
                }
            } label: {
                Image(systemName: "checkmark")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(gold)
                    .frame(width: 44, height: 44)
                    .background(gold.opacity(0.08))
                    .overlay {
                        Rectangle()
                            .strokeBorder(gold.opacity(0.5))
                    }
            }
            .buttonStyle(PrinceStudioButtonStyle())
            .disabled(draft == nil)
            .accessibilityLabel("Übernehmen")
        }
        .padding(16)
    }
    private static let materialNames: [String: LocalizedStringKey] = [
        "eyes": "Augen",
        "hair": "Haare",
        "hairBase": "Haaransatz",
        "hairLight": "Haarlicht",
        "hairShadow": "Haarschatten",
        "skin": "Haut",
        "cheek": "Wangen",
        "lips": "Lippen",
        "nose": "Nase",
        "crown": "Krone",
        "crownShadow": "Kronenschatten",
        "gems": "Edelsteine",
        "trim": "Metallverzierungen",
        "cape": "Umhang",
        "capeShadow": "Umhangschatten",
        "jacket": "Jacke",
        "collarLight": "Kragenlicht",
        "collarShadow": "Kragenschatten",
        "shoulder": "Schulterpanzer",
        "breastplate": "Brustplatte",
        "cloth": "Stoff",
        "sash": "Schärpe",
        "gloves": "Handschuhe",
        "gloveLight": "Handschuhlicht",
        "trousers": "Hose",
        "trouserLight": "Hosenfalten",
        "boots": "Stiefel",
        "bootLight": "Stiefellicht",
        "sole": "Sohlen",
        "ink": "Konturen",
    ]
    private func studioOption(
        _ title: String,
        icon: String,
        selected: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.system(size: 16))
                Text(title)
                    .font(
                        .system(
                            size: 10,
                            weight: .medium,
                            design: .monospaced
                        )
                    )
                    .tracking(1)
                Spacer(minLength: 0)
                if selected {
                    Image(systemName: "diamond.fill")
                        .font(.system(size: 8))
                }
            }
            .foregroundStyle(gold)
            .padding(.horizontal, 12)
            .frame(height: 48)
            .background(
                gold.opacity(selected ? 0.12 : 0.035)
            )
            .overlay {
                Rectangle()
                    .strokeBorder(
                        gold.opacity(selected ? 0.8 : 0.25)
                    )
            }
        }
        .buttonStyle(PrinceStudioButtonStyle())
    }
    private func sectionTitle(
        _ title: String
    ) -> some View {
        HStack(spacing: 10) {
            Rectangle()
                .fill(gold.opacity(0.25))
                .frame(height: 1)
            Text(title)
                .font(
                    .system(
                        size: 10,
                        design: .monospaced
                    )
                )
                .tracking(2)
                .foregroundStyle(gold.opacity(0.8))
                .fixedSize()
            Rectangle()
                .fill(gold.opacity(0.25))
                .frame(height: 1)
        }
        .padding(.vertical, 8)
    }
    private var studioFooter: some View {
        VStack(spacing: 10) {
            Rectangle()
                .fill(gold.opacity(0.2))
                .frame(height: 1)
            Text("ENVOY ENGINE")
                .font(
                    .system(
                        size: 9,
                        design: .monospaced
                    )
                )
                .tracking(5)
                .foregroundStyle(gold.opacity(0.5))
        }
        .padding(.bottom, 12)
    }
    private var exportControls: some View {
        VStack(spacing: 10) {
            sectionTitle("ARTWORK DATA")
            studioOption(
                "IMPORT JSON",
                icon: "square.and.arrow.down"
            ) {
                importing = true
            }
            studioOption(
                "EXPORT JSON",
                icon: "doc"
            ) {
                export(.json)
            }
            .disabled(draft == nil)
            studioOption(
                "EXPORT PNG",
                icon: "photo"
            ) {
                export(.png)
            }
            .disabled(draft == nil)
            sectionTitle("RESTORE")
            studioOption(
                "RESTORE ORIGINAL",
                icon: "arrow.counterclockwise"
            ) {
                confirmRestore = true
            }
            .disabled(PrinceAppearance.shared.original == nil)
        }
    }
    private func materialControls(
        _ artwork: Binding<PlayerArtwork>
    ) -> some View {
        VStack(spacing: 8) {
            sectionTitle("ROYAL MATERIALS")
            TextField("Material suchen", text: $materialSearch)
                .padding(12)
                .background(gold.opacity(0.06))
                .overlay { Rectangle().strokeBorder(gold.opacity(0.25)) }
            ForEach(
                artwork.wrappedValue.colors.keys.sorted().filter {
                    materialSearch.isEmpty
                        || $0.localizedCaseInsensitiveContains(materialSearch)
                },
                id: \.self
            ) { key in
                let stops = artwork.wrappedValue.colors[key] ?? []
                HStack(spacing: 12) {
                    Group {
                        if let name = Self.materialNames[key] {
                            Text(name)
                        } else {
                            Text(verbatim: key)
                        }
                    }
                    .font(
                        .system(
                            size: 13,
                            design: .serif
                        )
                    )
                    .foregroundStyle(gold)
                    Spacer(minLength: 8)
                    ScrollView(.horizontal) {
                        HStack(spacing: 6) {
                            ForEach(stops.indices, id: \.self) { index in
                                ColorPicker(
                                    "Farbe \(index + 1)",
                                    selection: colorBinding(key, index),
                                    supportsOpacity: false
                                )
                                .labelsHidden()
                                .frame(width: 44, height: 44)
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                }
                .padding(12)
                .background(gold.opacity(0.035))
                .overlay {
                    Rectangle()
                        .strokeBorder(gold.opacity(0.15))
                }
            }
        }
    }
    private func equipmentSlot(
        _ title: String,
        icon: String,
        equipped: Binding<Bool>
    ) -> some View {
        Button {
            equipped.wrappedValue.toggle()
            hasChanges = true
        } label: {
            VStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 30, weight: .light))
                    .foregroundStyle(
                        equipped.wrappedValue
                            ? gold
                            : gold.opacity(0.3)
                    )
                Text(title)
                    .font(
                        .system(
                            size: 10,
                            weight: .semibold,
                            design: .monospaced
                        )
                    )
                    .tracking(1)
                Text(
                    equipped.wrappedValue
                        ? "EQUIPPED"
                        : "HIDDEN"
                )
                .font(
                    .system(
                        size: 8,
                        design: .monospaced
                    )
                )
                .foregroundStyle(gold.opacity(0.6))
            }
            .foregroundStyle(gold)
            .frame(maxWidth: .infinity)
            .frame(height: 116)
            .background {
                LinearGradient(
                    colors: [
                        gold.opacity(
                            equipped.wrappedValue ? 0.12 : 0.02
                        ),
                        .black.opacity(0.5),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .overlay {
                Rectangle()
                    .strokeBorder(
                        gold.opacity(
                            equipped.wrappedValue ? 0.8 : 0.2
                        )
                    )
            }
        }
        .buttonStyle(PrinceStudioButtonStyle())
        .accessibilityValue(
            equipped.wrappedValue ? "Ausgerüstet" : "Ausgeblendet"
        )
    }
    private func equipmentControls(
        _ artwork: Binding<PlayerArtwork>
    ) -> some View {
        VStack(spacing: 12) {
            sectionTitle("ROYAL EQUIPMENT")
            LazyVGrid(
                columns: [
                    GridItem(.flexible()),
                    GridItem(.flexible()),
                    GridItem(.flexible()),
                ],
                spacing: 8
            ) {
                equipmentSlot(
                    "CROWN",
                    icon: "crown",
                    equipped: artwork.crown
                )
                equipmentSlot(
                    "CAPE",
                    icon: "tshirt",
                    equipped: artwork.cape
                )
                equipmentSlot(
                    "ARMOR",
                    icon: "shield",
                    equipped: artwork.shoulder
                )
            }
        }
    }
    private var appearanceControls: some View {
        VStack(spacing: 12) {
            sectionTitle("CHARACTER VIEW")
            HStack(spacing: 8) {
                studioOption(
                    "FULL BODY",
                    icon: "figure.stand",
                    selected: !portrait
                ) {
                    portrait = false
                }
                studioOption(
                    "PORTRAIT",
                    icon: "person.crop.rectangle",
                    selected: portrait
                ) {
                    portrait = true
                }
            }
            sectionTitle("CHARACTER POSE")
            studioOption(
                "THINKING POSE",
                icon: "brain",
                selected: thinking
            ) {
                thinking.toggle()
            }
            studioOption("ANIMATION", icon: "play.circle", selected: animated) {
                animated.toggle()
            }
            studioOption(
                "METAL FINISH",
                icon: "sparkles",
                selected: metalEnabled
            ) { metalEnabled.toggle() }
            HStack {
                Text("ZOOM").font(.caption.monospaced()).foregroundStyle(gold)
                Slider(value: $zoom, in: 0.75...2).accessibilityLabel(
                    "Vorschauzoom"
                )
                Button("\(Int(zoom * 100))%") { zoom = 1 }.foregroundStyle(gold)
            }
        }
    }
    private func controls(
        _ artwork: Binding<PlayerArtwork>
    ) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 4) {
                ForEach(StudioSection.allCases, id: \.self) { section in
                    Button {
                        activeSection = section
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: section.icon).font(
                                .system(size: 14)
                            )
                            Text(section.rawValue)
                        }
                        .font(
                            .system(
                                size: 9,
                                weight: .semibold,
                                design: .monospaced
                            )
                        )
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                        .foregroundStyle(
                            activeSection == section
                                ? gold
                                : gold.opacity(0.45)
                        )
                        .frame(maxWidth: .infinity)
                        .frame(height: 44)
                        .background(
                            activeSection == section
                                ? gold.opacity(0.1)
                                : Color.black.opacity(0.3)
                        )
                        .overlay {
                            Rectangle()
                                .strokeBorder(
                                    gold.opacity(
                                        activeSection == section
                                            ? 0.8 : 0.15
                                    )
                                )
                        }
                    }
                    .buttonStyle(PrinceStudioButtonStyle())
                }
            }
            ScrollView {
                VStack(spacing: 12) {
                    switch activeSection {
                    case .appearance:
                        appearanceControls
                    case .equipment:
                        equipmentControls(artwork)
                    case .materials:
                        materialControls(artwork)
                    case .export:
                        exportControls
                    }
                }
                .padding(.vertical, 4)
            }
            .scrollIndicators(.hidden)
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.black.opacity(0.3))
    }
    private func colorBinding(_ key: String, _ index: Int) -> Binding<Color> {
        Binding {
            guard let stops = draft?.colors[key], stops.indices.contains(index)
            else { return .clear }
            return Color(hex: stops[index])
        } set: { value in
            guard draft?.colors[key]?.indices.contains(index) == true else {
                return
            }
            let rgb = value.resolve(in: environment)
            let bytes = [rgb.red, rgb.green, rgb.blue].map {
                Int((($0.isFinite ? min(1, max(0, $0)) : 0) * 255).rounded())
            }
            draft?.colors[key]?[index] = String(
                format: "#%02X%02X%02X",
                bytes[0],
                bytes[1],
                bytes[2]
            )
            hasChanges = true
        }
    }
    private func export(_ type: UTType) {
        guard let draft else { return }
        do {
            if type == .png {
                let image = PrinceDrawing(draft).image(
                    portrait: portrait,
                    thinking: thinking,
                    scale: 4
                )
                guard let data = image?.pngData() else {
                    throw CocoaError(.fileWriteUnknown)
                }
                document = PrinceFile(data: data)
            } else {
                document = try PrinceFile(data: draft.data())
            }
            format = type
            exporting = true
        } catch { failure = error.localizedDescription }
    }
}
private nonisolated struct PrinceFile: FileDocument {
    static let readableContentTypes = [UTType.json, .png]
    let data: Data
    init(data: Data) { self.data = data }
    init(configuration: ReadConfiguration) throws {
        guard let bytes = configuration.file.regularFileContents else {
            throw CocoaError(.fileReadCorruptFile)
        }
        data = bytes
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
#Preview {
    PrinceStudio()
}

private struct PrinceStudioButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(enabled ? (configuration.isPressed ? 0.72 : 1) : 0.35)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(
                reduceMotion ? nil : .easeOut(duration: 0.12),
                value: configuration.isPressed
            )
    }
}
