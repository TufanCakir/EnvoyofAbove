//
//  EnvoyAudioStudio.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

struct EnvoyAudioStudio: View {
    private enum Panel: String, CaseIterable {
        case presets = "Presets"
        case fusion = "Fusion"
        case song = "Composition"
        case instruments = "Instruments"
        case steps = "Sequencer"
        case mixer = "Mixer"
        case effects = "Effects"
        case master = "Mastering"
        case export = "Export"
    }

    private struct Saved: Codable, Identifiable {
        let id: UUID
        let name: String
        let score: EnvoyScore
    }

    @Environment(\.dismiss) private var dismiss
    @AppStorage("envoy.audio.scores.v1") private var library = Data()
    @AppStorage("envoy.audio.diskLimitMB") private var diskLimitMB = 256
    @State private var song = EnvoyScore()
    @State private var panel = Panel.presets
    @State private var voice = Voice.lead
    @State private var name = ""
    @State private var saveError = false
    @FocusState private var editing: Bool
    private let audio = EnvoyAudioEngine.shared

    private var saved: [Saved] {
        (try? JSONDecoder().decode([Saved].self, from: library)) ?? []
    }

    var body: some View {
        GeometryReader { proxy in
            let wide = proxy.size.width >= 680
            VStack(spacing: 8) {
                navigation
                if wide {
                    HStack(alignment: .top, spacing: 16) {
                        ScrollView {
                            EnvoyAudioTransport()
                            summary
                            generate
                        }
                        .frame(maxWidth: .infinity)
                        editor
                    }
                } else {
                    if !editing && proxy.size.height > 480 {
                        EnvoyAudioTransport()
                    }
                    editor
                    if !editing { generate }
                }
            }
            .padding(12)
            .frame(maxWidth: 1100)
            .frame(maxWidth: .infinity)
        }
        .background { EnvoyStudioBackground() }
        .preferredColorScheme(.dark)
        .foregroundStyle(Color.envoyTextPrimary)
        .tint(Color.flameOrange)
        .alert("Unable to save composition", isPresented: $saveError) {
            Button("OK") {}
        }
    }

    private var navigation: some View {
        HStack {
            EnvoyNavigationButton("RETURN", symbol: "chevron.left") {
                dismiss()
            }
            Spacer()
            Text("AUDIO STUDIO").font(EnvoyDesign.buttonFont).tracking(2)
                .minimumScaleFactor(0.7).lineLimit(1).foregroundStyle(
                    Color.envoyGold
                )
                .accessibilityAddTraits(.isHeader)
            Spacer()
            Button {
                audio.stop()
                song = EnvoyScore()
                voice = .lead
                panel = .presets
                name = ""
                editing = false
            } label: {
                Image(systemName: "arrow.counterclockwise").frame(
                    width: 44,
                    height: 44
                )
            }
            .accessibilityLabel("Reset studio")
        }
    }

    private var editor: some View {
        VStack(spacing: 8) {
            ScrollViewReader { reader in
                ScrollView(.horizontal) {
                    HStack(spacing: 4) {
                        ForEach(Panel.allCases, id: \.rawValue) { item in
                            EnvoyStudioTab(
                                item.rawValue,
                                selected: item == panel
                            ) {
                                editing = false
                                panel = item
                                reader.scrollTo(item.rawValue, anchor: .center)
                            }
                            .frame(minWidth: 92)
                            .fixedSize(horizontal: true, vertical: false)
                            .id(item.rawValue)
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
            ScrollView {
                VStack(spacing: 10) {
                    switch panel {
                    case .presets: presets
                    case .fusion: fusion
                    case .song: composition
                    case .instruments, .mixer:
                        StudioInstruments(
                            song: $song,
                            voice: $voice,
                            mixer: panel == .mixer
                        )
                    case .steps: StudioSteps(song: $song)
                    case .effects, .master:
                        StudioProcessing(
                            master: $song.master,
                            mastering: panel == .master
                        )
                    case .export: StudioAudioExport(song: song)
                    }
                }
                .font(.subheadline)
                .padding(12)
                .frame(maxWidth: .infinity)
                .envoyPanel()
            }
            .id(panel)
            .scrollDismissesKeyboard(.interactively)
            .scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxWidth: .infinity)
    }

    private var summary: some View {
        VStack(spacing: 4) {
            Text(song.name.uppercased())
                .font(EnvoyDesign.buttonFont).foregroundStyle(Color.envoyGold)
                .multilineTextAlignment(.center)
            Text(
                "\(Int(song.settings.bpm.rounded())) BPM · \(song.bars) BARS · \(Int(song.duration.rounded())) SEC"
            )
            .font(.caption.monospaced()).foregroundStyle(
                Color.envoyTextSecondary
            )
        }
        .padding(.vertical, 4)
    }

    private var presets: some View {
        VStack(spacing: 10) {
            summary
            Picker(
                "Style",
                selection: Binding(
                    get: { song.look },
                    set: { look in
                        song.look = look
                        song.fusion = nil
                        song.tempo = nil
                        song.key = nil
                        song.scale = nil
                    }
                )
            ) {
                ForEach(EnvoyAudioLook.allCases) { look in
                    Text(look.rawValue).tag(look)
                }
            }
            Text(song.fusion == nil ? song.look.style.genre : "Weighted fusion")
            HStack {
                Button("Randomize") {
                    song.seed = .random(in: 1...999999)
                    song.look =
                        EnvoyAudioLook.allCases.randomElement() ?? .hellfire
                    song.fusion = nil
                }
                Spacer()
                Button("Use preset") { song.fusion = nil }
            }
            EnvoyMenuDivider()
            saveControls
        }
    }

    private var saveControls: some View {
        VStack {
            HStack {
                TextField("Composition name", text: $name)
                    .focused($editing)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { editing = false }
                Button("Save") {
                    let title = name.trimmingCharacters(
                        in: .whitespacesAndNewlines
                    )
                    store(
                        [
                            Saved(
                                id: UUID(),
                                name: title.isEmpty ? song.name : title,
                                score: song
                            )
                        ] + saved
                    )
                    editing = false
                    name = ""
                }
            }
            if !saved.isEmpty {
                Menu("Saved compositions (\(saved.count))") {
                    ForEach(saved) { item in
                        Button(item.name) { song = item.score }
                    }
                    Section("Delete") {
                        ForEach(saved) { item in
                            Button(item.name, role: .destructive) {
                                store(saved.filter { $0.id != item.id })
                            }
                        }
                    }
                }
            }
        }
    }

    private func store(_ items: [Saved]) {
        do { library = try JSONEncoder().encode(items) } catch {
            saveError = true
        }
    }

    private var fusion: some View {
        VStack(spacing: 8) {
            HStack {
                Button("Seeded fusion") {
                    song.fusion = .random(seed: song.seed)
                }
                Spacer()
                Button("Random fusion") {
                    song.seed = .random(in: 1...999999)
                    song.fusion = .random(seed: song.seed)
                }
            }
            if let mix = song.fusion {
                ForEach(EnvoyAudioLook.allCases) { look in
                    let weight =
                        mix.normalized.first { $0.look == look }?.weight ?? 0
                    HStack {
                        Text(look.rawValue).font(.caption).frame(
                            width: 105,
                            alignment: .leading
                        )
                        Slider(
                            value: Binding(
                                get: {
                                    song.fusion?.sources.first {
                                        $0.look == look
                                    }?.weight ?? 0
                                },
                                set: { value in
                                    guard var updated = song.fusion else {
                                        return
                                    }
                                    updated.sources.removeAll {
                                        $0.look == look
                                    }
                                    if value > 0 {
                                        updated.sources.append(
                                            .init(look: look, weight: value)
                                        )
                                    }

                                    song.fusion = updated
                                }
                            ),
                            in: 0...1,
                            step: 0.01
                        )
                        .accessibilityLabel(look.rawValue)
                        .tint(Color.audioSecondary)
                        Text(
                            weight,
                            format: .percent.precision(.fractionLength(0))
                        )
                        .font(.caption.monospacedDigit()).frame(width: 42)
                    }
                }
                StudioKnob("Morph", $song.morph)
                Text(
                    "Morph shifts roles from the first to the last active style over the song."
                )
                .font(.caption).foregroundStyle(Color.envoyTextSecondary)
                saveControls
            } else {
                Button("CREATE FUSION") {
                    song.fusion = .init(
                        sources: [
                            .init(look: .hellfire, weight: 0.4),
                            .init(look: .divine, weight: 0.25),
                            .init(look: .battle, weight: 0.35),
                        ],
                        seed: song.seed
                    )
                }.buttonStyle(EnvoyMenuButtonStyle())
            }
        }
    }

    private static let noteNames: [String] = [
        "C", "C♯", "D", "E♭", "E", "F", "F♯", "G", "A♭", "A", "B♭", "B",
    ]

    private var composition: some View {
        VStack(spacing: 5) {
            summary
            HStack {
                Text("Seed")
                TextField(
                    "Seed",
                    value: $song.seed,
                    format: .number.grouping(.never)
                )
                .focused($editing).keyboardType(.numbersAndPunctuation)
                .textFieldStyle(.roundedBorder)
                Button("Random") { song.seed = .random(in: 1...999999) }
            }
            Stepper("Bars · \(song.bars)", value: $song.bars, in: 1...128)
            Picker("Meter", selection: $song.beats) {
                Text("3/4").tag(3)
                Text("4/4").tag(4)
            }.pickerStyle(.segmented)
            StudioKnob(
                "Tempo",
                Binding(
                    get: { song.settings.bpm },
                    set: { song.tempo = $0.rounded() }
                ),
                60...210
            )
            Picker(
                "Key",
                selection: Binding(
                    get: { song.settings.root },
                    set: { song.key = $0 }
                )
            ) {
                ForEach(36...47, id: \.self) { midi in
                    Text(Self.noteNames[midi - 36]).tag(midi)
                }
            }
            Picker("Scale", selection: $song.scale) {
                Text("Preset scale").tag(SongScale?.none)
                ForEach(SongScale.allCases, id: \.rawValue) { scale in
                    Text(scale.rawValue).tag(Optional(scale))
                }
            }
            Text(
                "Progression · "
                    + song.settings.progression.map(String.init).joined(
                        separator: "  "
                    )
            )
            .font(.caption.monospaced())
            cacheControls
        }
    }

    private var cacheControls: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("AUDIO CACHE").font(EnvoyDesign.buttonFont).foregroundStyle(
                Color.envoyGold
            )
            LabeledContent("RAM · \(audio.cachedTracks) tracks") {
                Text(
                    "\(audio.cacheSizeMB, format: .number.precision(.fractionLength(1))) MiB"
                )
            }
            LabeledContent("Disk · \(audio.diskStats.tracks) tracks") {
                Text(
                    "\(Double(audio.diskStats.bytes) / 1_048_576, format: .number.precision(.fractionLength(1))) MiB"
                )
            }
            LabeledContent(
                "Last source",
                value: audio.cacheSource?.rawValue ?? "—"
            )
            Picker("Disk limit", selection: $diskLimitMB) {
                ForEach([0, 64, 128, 256, 512, 1024], id: \.self) { size in
                    Text("\(size) MiB").tag(size)
                }
            }
            Button("Clear Memory Cache") { audio.clearMemoryCache() }
            Button("Clear Disk Cache") { audio.clearDiskCache() }
            Button("Clear All Caches", role: .destructive) {
                audio.clearCache()
            }
            if let error = audio.cacheError {
                Text(error).foregroundStyle(.secondary)
            }
        }
        .font(.caption.monospaced())
        .task { await audio.refreshDiskStats() }
    }

    private var generate: some View {
        Button {
            editing = false
            if audio.isPreparing {
                audio.stop()
            } else {
                audio.start(score: song, loop: audio.loopEnabled)
            }
        } label: {
            Text(
                audio.isPreparing
                    ? "CANCEL RENDER"
                    : song.duration > 240
                        ? "PREVIEW LIMIT · 240 SEC"
                        : (song.fusion == nil
                            ? "GENERATE & PLAY" : "FUSE & PLAY")
            )
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(EnvoyMenuButtonStyle())
        .disabled(!audio.isPreparing && song.duration > 240)
    }
}

#Preview("Portrait") { EnvoyAudioStudio() }
#Preview("Landscape", traits: .landscapeLeft) { EnvoyAudioStudio() }
