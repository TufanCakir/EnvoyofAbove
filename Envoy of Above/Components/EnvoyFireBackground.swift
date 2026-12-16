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

    var body: some View {
        EnvoyArtworkView(
            configuration: ArtworkConfiguration(
                showLogo: false,
                showSparks: sparks,
                backgroundIntensity: Double(intensity)
            ),
            fillsContainer: true
        )
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
