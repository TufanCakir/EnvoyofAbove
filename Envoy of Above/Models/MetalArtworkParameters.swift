//
//  MetalArtworkParameters.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 15.12.26.
//

import SwiftUI

// Matches Uniforms in EnvoyFireShaders.metal. Each row is 16 bytes.
nonisolated struct MetalArtworkParameters: Sendable, Equatable {
    var grade, fire, bloom, air, text, base, layers, shape, combustion,
        stone: SIMD4<Float>

    // The scene is independent of grading, bloom settings and the title glow switch.
    var sceneKey: Self {
        var key = self
        key.grade = .zero
        key.bloom = .zero
        key.text.z = 0
        return key
    }

    var bloomKey: SIMD3<Float> {
        SIMD3(bloom.x, bloom.z, text.z)
    }

    init(_ c: ArtworkConfiguration) {
        let e = c.effects
        shape = .init(
            Float(e.density),
            Float(e.length),
            Float(e.thickness),
            Float(e.turbulence)
        )
        combustion = .init(
            Float(e.edge),
            Float(e.detail),
            Float(e.core),
            Float(e.filaments)
        )
        stone = .init(
            Float(e.roughness),
            Float(e.rockDetail),
            Float(e.illumination),
            Float(c.logoScale)
        )
        grade = .init(
            Float(e.exposure),
            Float(e.contrast),
            Float(e.saturation),
            Float(e.grain)
        )
        fire = .init(
            Float(e.temperature),
            Float(e.intensity),
            Float(e.distortion),
            Float(c.seed)
        )
        bloom = .init(
            Float(e.radius),
            Float(e.bloom),
            Float(e.threshold),
            Float(e.vignette)
        )
        air = .init(
            Float(e.smoke),
            Float(e.scattering),
            c.showSparks ? Float(e.embers) : 0,
            c.showBackground ? Float(c.backgroundIntensity) : 0
        )
        text = .init(
            Float(c.titleHeat),
            Float(c.titleDistortion),
            c.titleGlow ? 1 : 0,
            c.look == .black ? 1 : 0
        )
        var environment = EnvironmentValues()
        environment.colorScheme = .dark
        let color = c.backgroundColor.resolve(in: environment)
        base = .init(
            color.linearRed,
            color.linearGreen,
            color.linearBlue,
            c.transparentBackground ? 0 : 1
        )
        let titleOffset = c.showLogo ? (c.logoScale + 0.025) / 2 : 0
        layers = .init(
            c.showLogo ? 1 : 0,
            c.showTitle && !c.title.isEmpty ? 1 : 0,
            Float(titleOffset),
            Float(c.titleScale)
        )
        if !c.showLogo {
            stone.w = 0
        }

        if !c.showLogo && (!c.showTitle || c.title.isEmpty) {

            shape = .zero
            combustion = .zero
            fire.z = 0
        }
        if !c.showTitle {
            text.x = 0
            text.y = 0
            text.z = 0
            layers.z = 0
            layers.w = 0
        }
        if c.transparentBackground { base = .zero }
        if c.transparentBackground || !c.showBackground {
            air.x = 0
            air.y = 0
            air.w = 0
            stone.x = 0
            stone.y = 0
            stone.z = 0
        }
        if e.bloom == 0 {
            bloom.x = 0
            bloom.z = 0
            text.z = 0
        }
    }
}
