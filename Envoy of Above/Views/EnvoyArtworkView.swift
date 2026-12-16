//
//  EnvoyArtworkView.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 15.12.26.
//

import SwiftUI

struct EnvoyArtworkView: View {
    let configuration: ArtworkConfiguration
    var fillsContainer = false

    @Environment(\.displayScale) private var displayScale
    @State private var image: CGImage?
    @State private var failure: String?

    private struct Request: Equatable {
        let config: ArtworkConfiguration
        let size: CGSize

        static func == (lhs: Request, rhs: Request) -> Bool {
            lhs.size == rhs.size
                && ArtworkMasks.Layout(lhs.config)
                    == ArtworkMasks.Layout(rhs.config)
                && MetalArtworkParameters(lhs.config)
                    == MetalArtworkParameters(rhs.config)
        }
    }

    var body: some View {
        if fillsContainer {
            surface
        } else {
            surface.aspectRatio(configuration.preset.size, contentMode: .fit)
        }
    }

    private var surface: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let scale = min(
                displayScale,
                1536 / max(1, size.width, size.height)
            )
            let pixels = CGSize(
                width: (size.width * scale).rounded(),
                height: (size.height * scale).rounded()
            )
            let request = Request(config: configuration, size: pixels)
            ZStack {
                if let image {
                    Image(decorative: image, scale: 1, orientation: .up)
                        .resizable()
                }
                if let failure {
                    Text(failure).font(.caption).padding().background(
                        .regularMaterial
                    )
                }
            }
            .frame(width: size.width, height: size.height)
            .task(id: request) {
                guard pixels.width > 0, pixels.height > 0 else { return }
                do {
                    if image != nil {
                        try await Task.sleep(for: .milliseconds(65))
                    }
                    let result = try await MetalArtworkRenderer.shared.image(
                        request.config,
                        size: pixels
                    )
                    try Task.checkCancellation()
                    image = result
                    failure = nil
                } catch {
                    if !Task.isCancelled {
                        failure = error.localizedDescription
                    }
                }
            }
        }
    }
}
