//
//  ArtworkConfiguration.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 15.12.26.
//

import SwiftUI

nonisolated struct ArtworkConfiguration: Equatable, Sendable {
    var look = ArtworkLook.hellfire
    var effects = ArtworkLook.hellfire.settings
    var seed = 42

    var preset: ArtworkPreset = .appIcon

    var title = "ENVOY OF ABOVE"

    var showLogo = true
    var showTitle = false
    var showBackground = true
    var showSparks = true

    var transparentBackground = false

    var backgroundIntensity: Double = 0.85

    var logoScale: Double = 0.90
    var logoRotation: Double = 0

    var logoOffsetX: Double = 0
    var logoOffsetY: Double = 0

    var titleScale: Double = 0.075
    var titleHeat: Double = 0.18
    var titleDistortion: Double = 0.08

    var titleGlow = true

    var backgroundColor: Color = .black
}

nonisolated struct CinematicSettings: Equatable, Sendable {
    var exposure = 0.0
    var contrast = 1.08
    var saturation = 1.05
    var temperature = 0.52
    var intensity = 1.15
    var radius = 1.0
    var bloom = 0.32
    var threshold = 0.85
    var smoke = 0.85
    var scattering = 0.65
    var grain = 0.025
    var vignette = 0.72
    var distortion = 0.55
    var embers = 0.8
    var density = 1.0
    var length = 1.0
    var thickness = 1.0
    var turbulence = 1.0
    var edge = 1.0
    var detail = 1.0
    var core = 1.0
    var filaments = 1.0
    var roughness = 1.0
    var rockDetail = 1.0
    var illumination = 1.0
}

nonisolated enum ArtworkLook: String, CaseIterable, Sendable {
    case hellfire = "Infernal Hellfire"
    case original = "Original Hellfire"
    case cinematic = "Cinematic Hellfire"
    case crimson = "Crimson Abyss"
    case ash = "Ashen World"
    case divine = "Divine Light"
    case golden = "Golden Heaven"
    case infernal = "Infernal Darkness"
    case black = "Black Flame"

    var settings: CinematicSettings {
        switch self {
        case .hellfire:
            .init(
                contrast: 1.01,
                saturation: 1.0,
                temperature: 0.5,
                intensity: 1.2,
                radius: 1.05,
                bloom: 0.29,
                threshold: 1.32,
                smoke: 0.38,
                scattering: 0.52,
                grain: 0.012,
                vignette: 0.54,
                distortion: 0.53,
                embers: 0.53
            )
        case .original:
            .init(
                contrast: 1,
                saturation: 1.18,
                temperature: 0.44,
                radius: 0.6,
                bloom: 0.18,
                smoke: 0.35,
                grain: 0.01,
                distortion: 0.85
            )
        case .cinematic:
            .init()
        case .crimson:
            .init(
                exposure: -0.3,
                contrast: 1.16,
                saturation: 1.22,
                temperature: 0.08,
                intensity: 1.5,
                bloom: 0.46,
                smoke: 1.35,
                scattering: 1.1
            )
        case .ash:
            .init(
                exposure: -0.2,
                saturation: 0.12,
                temperature: 0.38,
                intensity: 0.75,
                bloom: 0.12,
                smoke: 1.7,
                scattering: 1.2,
                grain: 0.055,
                embers: 1.7
            )
        case .divine:
            .init(
                exposure: 0.65,
                contrast: 0.92,
                saturation: 0.65,
                temperature: 1,
                radius: 1.5,
                bloom: 0.55,
                threshold: 0.65,
                scattering: 1.5,
                grain: 0.01,
                vignette: 0.38,
                distortion: 0.25
            )
        case .golden:
            .init(
                exposure: 0.2,
                saturation: 1.15,
                temperature: 0.79,
                radius: 1.3,
                bloom: 0.42,
                scattering: 1.2,
                embers: 1.25
            )
        case .infernal:
            .init(
                exposure: -0.85,
                contrast: 1.27,
                temperature: 0.26,
                intensity: 1.8,
                bloom: 0.24,
                smoke: 1.5,
                vignette: 0.95,
                distortion: 0.9
            )
        case .black:
            .init(
                exposure: -0.45,
                contrast: 1.25,
                saturation: 0.78,
                temperature: 0.2,
                radius: 1.25,
                bloom: 0.55,
                threshold: 0.45,
                smoke: 1.2,
                scattering: 1.1
            )
        }
    }
}
