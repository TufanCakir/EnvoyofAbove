//
//  StudioAudioExport.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

struct StudioAudioExport: View {
    let song: EnvoyScore
    @State private var options = EnvoyAudioExport()
    @State private var task: Task<Void, Never>?
    @State private var progress = 0.0
    @State private var result: URL?
    @State private var failure: String?

    var body: some View {
        VStack(spacing: 10) {
            Group {
                Picker("Container", selection: $options.format) {
                    ForEach(EnvoyAudioExport.Format.allCases, id: \.rawValue) {
                        format in
                        Text(format.rawValue.uppercased()).tag(format)
                    }
                }
                .pickerStyle(.segmented)
                .onChange(of: options.format) { _, format in
                    if format == .m4a && options.rate == 96000 {
                        options.rate = 48000
                    }
                }
                Picker("Sample rate", selection: $options.rate) {
                    Text("44.1 kHz").tag(44100)
                    Text("48 kHz").tag(48000)
                    if options.format != .m4a { Text("96 kHz").tag(96000) }
                }
                .pickerStyle(.segmented)
                if options.format == .m4a {
                    Text("AAC · 256 kbps").font(.caption)
                } else {
                    Picker("Precision", selection: $options.bits) {
                        Text("16 bit").tag(16)
                        Text("24 bit").tag(24)
                        Text("32 float").tag(32)
                    }
                    .pickerStyle(.segmented)
                }
                Picker("Stem", selection: $options.stem) {
                    Text("Full stereo mix").tag(Voice?.none)
                    ForEach(Voice.allCases, id: \.rawValue) { voice in
                        Text(voice.rawValue.uppercased()).tag(Optional(voice))
                    }
                }
                Toggle("Loop ending", isOn: $options.loop)
            }
            .disabled(task != nil)
            if let failure {
                Text(failure).foregroundStyle(Color.audioFailed).font(.caption)
            }
            if task != nil {
                ProgressView(value: progress)
                Button("Cancel export") { task?.cancel() }
            } else {
                Button("RENDER AUDIO", action: render).buttonStyle(
                    EnvoyMenuButtonStyle()
                )
                if let result {
                    ShareLink(item: result) {
                        Label(
                            "Save or share \(result.lastPathComponent)",
                            systemImage: "square.and.arrow.up"
                        )
                    }
                    .font(.caption)
                }
            }
        }
        .onDisappear { task?.cancel() }
    }

    private func render() {
        let config = options
        let snapshot = song
        failure = nil
        progress = 0
        result = nil
        task = Task {
            defer { task = nil }
            let worker = Task.detached(priority: .utility) {
                try config.write(snapshot) { fraction in
                    Task { @MainActor in progress = fraction }
                }
            }
            do {
                result = try await withTaskCancellationHandler {
                    try await worker.value
                } onCancel: {
                    worker.cancel()
                }
            } catch {
                if !Task.isCancelled { failure = error.localizedDescription }
            }
        }
    }
}
