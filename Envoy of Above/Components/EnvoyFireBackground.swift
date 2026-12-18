//
//  EnvoyFireBackground.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 15.12.26.
//

import SwiftUI

struct EnvoyFireBackground: View {

    var intensity: Float = 0.85
    var sparks = true
    var look: ArtworkLook = .hellfire

    private var configuration: ArtworkConfiguration {

        ArtworkConfiguration(
            look: look,
            effects: look.settings,
            showLogo: false,
            showSparks: false,
            backgroundIntensity: Double(intensity)
        )
    }

    var body: some View {

        ZStack {

            EnvoyArtworkView(
                configuration: configuration,
                fillsContainer: true
            )

            if sparks {
                EnvoyEmberView(
                    intensity: Double(intensity),
                    particleCount: 90,
                    configuration: configuration
                )
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
