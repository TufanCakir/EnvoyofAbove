//
//  EnvoyFireText.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 15.12.26.
//

import SwiftUI

struct EnvoyFireText: View {

    let title: String

    var look: ArtworkLook = .hellfire
    var scale: Double = 0.24
    var heat: Double = 0.18
    var distortion: Double = 0.08
    var seed: Int = 42

    private var configuration: ArtworkConfiguration {

        var config = ArtworkConfiguration()

        config.preset = .banner
        config.look = look
        config.effects = look.settings
        config.seed = seed

        config.title = title
        config.showLogo = false
        config.showTitle = true
        config.showBackground = false
        config.showSparks = false
        config.transparentBackground = true

        config.titleScale = scale
        config.titleHeat = heat
        config.titleDistortion = distortion
        config.titleGlow = true

        return config
    }

    var body: some View {

        EnvoyArtworkView(
            configuration: configuration,
            fillsContainer: true
        )
        .accessibilityLabel(title)
    }
}

#Preview {

    VStack(spacing: 24) {

        EnvoyFireText(
            title: "ENVOY OF ABOVE",
            look: .hellfire,
            scale: 0.40,
            heat: 0.12,
            distortion: 0.15
        )
        .frame(height: 180)

        EnvoyFireText(
            title: "THE CROWN PRINCE",
            look: .golden,
            scale: 0.30
        )
        .frame(height: 120)

        EnvoyFireText(
            title: "THE DEMON KING",
            look: .crimson,
            scale: 0.30
        )
        .frame(height: 120)
    }
    .padding()
    .background(Color.envoyBackground)
}
