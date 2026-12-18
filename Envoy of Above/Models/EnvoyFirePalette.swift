//
//  EnvoyFirePalette.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 18.12.26.
//

import SwiftUI

enum EnvoyFirePalette {

    static let charcoal = SIMD3<Double>(8, 2, 1) / 255
    static let ember = SIMD3<Double>(53, 5, 0) / 255
    static let crimson = SIMD3<Double>(140, 16, 0) / 255
    static let red = SIMD3<Double>(230, 43, 0) / 255
    static let orange = SIMD3<Double>(255, 101, 0) / 255
    static let gold = SIMD3<Double>(255, 176, 0) / 255
    static let yellow = SIMD3<Double>(255, 230, 90) / 255
    static let white = SIMD3<Double>(255, 253, 224) / 255

    static func color(
        heat: Double,
        configuration: ArtworkConfiguration
    ) -> Color {

        let effects = configuration.effects

        let h = clamp(
            clamp(heat) + (effects.temperature - 0.5) * 0.55
        )

        var rgb = linear(charcoal)

        if configuration.look == .black {

            rgb = mix(
                SIMD3(0.12, 0.005, 0.35),
                SIMD3(0.85, 0.65, 1.0),
                smoothstep(0.45, 1.0, h)
            )

        } else {

            rgb = mix(
                rgb,
                linear(ember),
                smoothstep(0.00, 0.12, h)
            )

            rgb = mix(
                rgb,
                linear(crimson),
                smoothstep(0.12, 0.26, h)
            )

            rgb = mix(
                rgb,
                linear(red),
                smoothstep(0.26, 0.40, h)
            )

            rgb = mix(
                rgb,
                linear(orange),
                smoothstep(0.40, 0.55, h)
            )

            rgb = mix(
                rgb,
                linear(gold),
                smoothstep(0.55, 0.70, h)
            )

            rgb = mix(
                rgb,
                linear(yellow),
                smoothstep(0.70, 0.86, h)
            )

            rgb = mix(
                rgb,
                linear(white),
                smoothstep(0.86, 1.00, h)
            )
        }

        let energy = 0.08 + pow(h, 2.35) * 3.9

        rgb *= energy * effects.intensity
        rgb *= pow(2, effects.exposure)

        rgb = SIMD3(
            toneMap(rgb.x),
            toneMap(rgb.y),
            toneMap(rgb.z)
        )

        let luminance =
            rgb.x * 0.2126 + rgb.y * 0.7152 + rgb.z * 0.0722

        rgb = mix(
            SIMD3(repeating: luminance),
            rgb,
            effects.saturation
        )

        return Color(
            .sRGBLinear,
            red: pow(clamp(rgb.x), effects.contrast),
            green: pow(clamp(rgb.y), effects.contrast),
            blue: pow(clamp(rgb.z), effects.contrast),
            opacity: 1
        )
    }

    private static func clamp(_ x: Double) -> Double {
        min(max(x, 0), 1)
    }

    private static func mix(
        _ a: SIMD3<Double>,
        _ b: SIMD3<Double>,
        _ t: Double
    ) -> SIMD3<Double> {
        a + (b - a) * t
    }

    private static func smoothstep(
        _ a: Double,
        _ b: Double,
        _ x: Double
    ) -> Double {
        let t = clamp((x - a) / (b - a))
        return t * t * (3 - 2 * t)
    }

    private static func linear(
        _ rgb: SIMD3<Double>
    ) -> SIMD3<Double> {

        func convert(_ x: Double) -> Double {
            x <= 0.04045
                ? x / 12.92
                : pow((x + 0.055) / 1.055, 2.4)
        }

        return SIMD3(
            convert(rgb.x),
            convert(rgb.y),
            convert(rgb.z)
        )
    }

    private static func toneMap(_ x: Double) -> Double {
        clamp(
            (x * (2.51 * x + 0.03)) / (x * (2.43 * x + 0.59) + 0.14)
        )
    }
}
