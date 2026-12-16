//
//  EnvoyAudioLook.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import Foundation

nonisolated enum EnvoyAudioLook: String, CaseIterable, Identifiable, Codable,
    Sendable
{

    case hellfire = "Infernal Hellfire"
    case divine = "Divine Light"
    case golden = "Golden Heaven"
    case crimson = "Crimson Abyss"
    case ash = "Ashen World"
    case black = "Black Flame"
    case battle = "Battle Theme"
    case cinematic = "Cinematic Theme"

    var id: String { rawValue }

    var settings: EnvoyAudioSettings {

        switch self {

        case .hellfire:
            .init(
                bpm: 140,
                root: 38,
                progression: [0, -4, 3, -5],
                drive: 2.8,
                bass: 0.85,
                lead: 0.65,
                drums: 0.9,
                atmosphere: 0.3
            )

        case .divine:
            .init(
                bpm: 128,
                root: 45,
                progression: [0, -5, -3, -7],
                drive: 1.2,
                bass: 0.6,
                lead: 0.95,
                drums: 0.65,
                atmosphere: 0.85
            )

        case .golden:
            .init(
                bpm: 132,
                root: 41,
                progression: [0, 3, 7, 5],
                drive: 1.5,
                bass: 0.7,
                lead: 0.9,
                drums: 0.75,
                atmosphere: 0.6
            )

        case .crimson:
            .init(
                bpm: 150,
                root: 36,
                progression: [0, 1, -2, 3],
                drive: 3.8,
                bass: 1.0,
                lead: 0.6,
                drums: 1.0,
                atmosphere: 0.2
            )

        case .ash:
            .init(
                bpm: 110,
                root: 40,
                progression: [0, -2, -5, 1],
                drive: 1.8,
                bass: 0.7,
                lead: 0.4,
                drums: 0.8,
                atmosphere: 0.9
            )

        case .black:
            .init(
                bpm: 145,
                root: 37,
                progression: [0, 1, -5, -2],
                drive: 4.0,
                bass: 0.95,
                lead: 0.5,
                drums: 0.95,
                atmosphere: 0.5
            )

        case .battle:
            .init(
                bpm: 170,
                root: 38,
                progression: [0, 3, -2, -5],
                drive: 3.5,
                bass: 1.0,
                lead: 0.85,
                drums: 1.0,
                atmosphere: 0.15
            )

        case .cinematic:
            .init(
                bpm: 136,
                root: 38,
                progression: [0, -4, -7, -5],
                drive: 2.2,
                bass: 0.8,
                lead: 0.85,
                drums: 0.85,
                atmosphere: 0.75
            )
        }
    }
}

nonisolated struct EnvoyAudioSettings: Equatable, Codable, Sendable {

    var bpm: Double = 140
    var root: Int = 38

    var progression: [Int] = [0, -4, 3, -5]

    var drive: Double = 2.0
    var bass: Double = 0.8
    var lead: Double = 0.7
    var drums: Double = 0.8
    var atmosphere: Double = 0.5
}
