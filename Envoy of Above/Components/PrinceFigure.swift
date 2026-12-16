//
//  PrinceFigure.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

struct PrinceStudioPreview: View {
    @Environment(\.dismiss) private var dismiss
    @State private var thinking = false

    var body: some View {
        NavigationStack {
            VStack {
                PrinceFigure(thinking: thinking)
                    .padding()
                Toggle("Denkpose", isOn: $thinking)
                    .padding()
            }
            .background { EnvoyStudioBackground() }
            .navigationTitle("Kronprinz")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                Button("Fertig") { dismiss() }
            }
        }
        .tint(EnvoyMenuTheme.gold)
        .preferredColorScheme(.dark)
    }
}

struct PrinceFigure: View {
    var portrait = false
    var thinking = false
    var animated = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var phase

    var body: some View {
        let still = reduceMotion || !animated
        TimelineView(
            .animation(
                minimumInterval: 1.0 / 24,
                paused: still || phase != .active
            )
        ) { tick in
            let time = still ? 0 : tick.date.timeIntervalSinceReferenceDate
            Canvas { context, size in
                PrinceDrawing(time: time, thinking: thinking)
                    .draw(in: context, size: size, portrait: portrait)
            }
            .colorEffect(ShaderLibrary.royalFinish())
        }
        .aspectRatio(portrait ? 1.2 : 0.64, contentMode: .fit)
        .accessibilityLabel("Kronprinz")
    }
}

#Preview {
    PrinceStudioPreview()
}
