//
//  ColorExtension.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 16.12.26.
//

import SwiftUI

// MARK: - Global Color System

extension Color {

    // MARK: - Environment

    nonisolated static let envoyVoid = Color(hex: "#050302")
    nonisolated static let envoyDark = Color(hex: "#090605")
    nonisolated static let envoySurface = Color(hex: "#100A06")
    nonisolated static let envoyElevated = Color(hex: "#21150D")
    nonisolated static let envoyBorder = Color(hex: "#493421")

    nonisolated static let backgroundColor = Color(hex: "#000000")

    // MARK: - Interface

    nonisolated static let envoyMuted = Color(hex: "#927354")
    nonisolated static let envoyGoldDark = Color(hex: "#986B36")
    nonisolated static let envoyGold = Color(hex: "#D5AE77")
    nonisolated static let envoyGoldLight = Color(hex: "#EDC48B")
    nonisolated static let envoyIvory = Color(hex: "#F5E9D7")

    // MARK: - Typography

    nonisolated static let envoyTextPrimary = envoyIvory
    nonisolated static let envoyTextSecondary = Color(hex: "#B6A18B")
    nonisolated static let envoyTextDisabled = Color(hex: "#99816A")

    // MARK: - Infernal Fire

    nonisolated static let maroon = Color(hex: "#800000")
    nonisolated static let emberRed = Color(hex: "#DC3008")
    nonisolated static let flameOrange = Color(hex: "#FF760D")
    nonisolated static let moltenGold = Color(hex: "#FFD04B")
    nonisolated static let flameCore = Color(hex: "#FFF4B0")

    nonisolated static let infernalAbyss = Color(hex: "#350500")
    nonisolated static let infernalCrimson = Color(hex: "#8C1000")
    nonisolated static let infernalHellfire = Color(hex: "#E62B00")
    nonisolated static let infernalEmber = Color(hex: "#FFB000")

    // MARK: - Heaven

    nonisolated static let divineShadow = Color(hex: "#343C54")
    nonisolated static let divineBlue = Color(hex: "#819EC8")
    nonisolated static let divineSilver = Color(hex: "#C8D6E8")
    nonisolated static let divineLight = Color(hex: "#FFF1CE")
    nonisolated static let divineWhite = Color(hex: "#FFFFFF")

    // MARK: - Arcane

    nonisolated static let arcaneAbyss = Color(hex: "#170D21")
    nonisolated static let arcaneShadow = Color(hex: "#302044")
    nonisolated static let arcanePurple = Color(hex: "#7856C8")
    nonisolated static let arcaneFusion = Color(hex: "#A67AD9")
    nonisolated static let arcaneLight = Color(hex: "#D8C2FF")

    // MARK: - Elements

    nonisolated static let elementFire = flameOrange
    nonisolated static let elementWater = Color(hex: "#397FC4")
    nonisolated static let elementIce = Color(hex: "#70C8E8")
    nonisolated static let elementEarth = Color(hex: "#84603C")
    nonisolated static let elementWind = Color(hex: "#A2D8C2")
    nonisolated static let elementLightning = Color(hex: "#F6DB68")
    nonisolated static let elementPoison = Color(hex: "#619B50")
    nonisolated static let elementDarkness = arcaneShadow
    nonisolated static let elementLight = divineLight

    // MARK: - Gameplay

    nonisolated static let envoyHealth = Color(hex: "#C93434")
    nonisolated static let envoyEnergy = Color(hex: "#E6A23C")
    nonisolated static let envoyMana = Color(hex: "#687ED6")
    nonisolated static let envoyShield = divineBlue
    nonisolated static let envoyDamage = emberRed
    nonisolated static let envoyHealing = Color(hex: "#69A86D")
    nonisolated static let envoyReward = moltenGold

    // MARK: - Status

    nonisolated static let envoySuccess = envoyHealing
    nonisolated static let envoyWarning = envoyEnergy
    nonisolated static let envoyDanger = Color(hex: "#FF4545")
    nonisolated static let envoyInformation = divineBlue

    // MARK: - Audio

    nonisolated static let audioPrimary = envoyGold
    nonisolated static let audioSecondary = arcaneFusion
    nonisolated static let audioWaveform = envoyGoldLight
    nonisolated static let audioPlaying = envoyGold
    nonisolated static let audioPaused = envoyWarning
    nonisolated static let audioRendering = flameOrange
    nonisolated static let audioFailed = envoyDanger
    nonisolated static let audioIdle = envoyMuted

    // MARK: - Card Rarity

    nonisolated static let rarityCommon = Color(hex: "#A09A92")
    nonisolated static let rarityUncommon = elementPoison
    nonisolated static let rarityRare = elementWater
    nonisolated static let rarityEpic = arcanePurple
    nonisolated static let rarityLegendary = moltenGold
    nonisolated static let rarityMythic = infernalHellfire
    nonisolated static let rarityDivine = divineLight

    // MARK: - Semantic UI

    nonisolated static let envoyBackground = envoyDark
    nonisolated static let envoyAccent = envoyGold
    nonisolated static let envoySelection = envoyGoldLight
    nonisolated static let envoyPanel = envoySurface
    nonisolated static let envoyButtonBackground = envoyElevated
    nonisolated static let envoyButtonBorder = envoyGoldDark
    nonisolated static let envoyDivider = envoyBorder

    // MARK: - HEX Initializer
    // Supports RGB, RGBA, RRGGBB and RRGGBBAA.

    nonisolated init(hex: String) {

        var cleaned = hex.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        if cleaned.hasPrefix("#") {

            cleaned.removeFirst()

        } else if cleaned.lowercased().hasPrefix("0x") {

            cleaned.removeFirst(2)
        }

        if cleaned.count == 3 || cleaned.count == 4 {

            cleaned = cleaned.map {
                String(repeating: String($0), count: 2)
            }
            .joined()
        }

        guard
            cleaned.count == 6 || cleaned.count == 8,
            cleaned.utf8.allSatisfy({
                (48...57).contains($0) || (65...70).contains($0)
                    || (97...102).contains($0)
            }),
            let value = UInt64(cleaned, radix: 16)
        else {

            self = .black

            return
        }

        let red: Double
        let green: Double
        let blue: Double
        let alpha: Double

        if cleaned.count == 8 {

            red = Double((value >> 24) & 0xFF) / 255
            green = Double((value >> 16) & 0xFF) / 255
            blue = Double((value >> 8) & 0xFF) / 255
            alpha = Double(value & 0xFF) / 255

        } else {

            red = Double((value >> 16) & 0xFF) / 255
            green = Double((value >> 8) & 0xFF) / 255
            blue = Double(value & 0xFF) / 255
            alpha = 1
        }

        self.init(
            .sRGB,
            red: red,
            green: green,
            blue: blue,
            opacity: alpha
        )
    }

    // MARK: - Numeric HEX Initializer

    nonisolated init(
        hex: UInt32,
        opacity: Double = 1
    ) {

        let safeOpacity =
            opacity.isFinite
            ? min(1, max(0, opacity))
            : 1

        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: safeOpacity
        )
    }
}

// MARK: - Global Linear Gradients

extension LinearGradient {

    // MARK: - Original Gradients

    nonisolated static var envoyFire: LinearGradient {

        LinearGradient(
            colors: [
                .emberRed,
                .flameOrange,
                .moltenGold,
                .flameCore,
                .flameOrange,
                .emberRed,
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    nonisolated static var envoyOfAboveBackground: LinearGradient {

        LinearGradient(
            colors: [
                .backgroundColor,
                .maroon,
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    nonisolated static var envoyOfAboveText: LinearGradient {

        LinearGradient(
            colors: [
                .divineWhite,
                .maroon,
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    // MARK: - Environment

    nonisolated static var envoyEnvironment: LinearGradient {

        LinearGradient(
            colors: [
                .envoyElevated,
                .envoyDark,
                .envoyVoid,
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    // MARK: - Gold

    nonisolated static var envoyGold: LinearGradient {

        LinearGradient(
            colors: [
                .envoyGoldDark,
                .envoyGold,
                .envoyGoldLight,
                .divineLight,
            ],
            startPoint: .bottom,
            endPoint: .top
        )
    }

    // MARK: - Infernal

    nonisolated static var envoyInfernal: LinearGradient {

        LinearGradient(
            colors: [
                .infernalAbyss,
                .infernalCrimson,
                .infernalHellfire,
                .flameOrange,
                .flameCore,
            ],
            startPoint: .bottom,
            endPoint: .top
        )
    }

    // MARK: - Heaven

    nonisolated static var envoyHeaven: LinearGradient {

        LinearGradient(
            colors: [
                .divineShadow,
                .divineBlue,
                .divineSilver,
                .divineWhite,
            ],
            startPoint: .bottom,
            endPoint: .top
        )
    }

    // MARK: - Arcane

    nonisolated static var envoyArcane: LinearGradient {

        LinearGradient(
            colors: [
                .arcaneAbyss,
                .arcaneShadow,
                .arcanePurple,
                .arcaneLight,
            ],
            startPoint: .bottomLeading,
            endPoint: .topTrailing
        )
    }

    // MARK: - Audio Fusion

    nonisolated static var envoyFusion: LinearGradient {

        LinearGradient(
            colors: [
                .audioPrimary,
                .audioSecondary,
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    // MARK: - Black Flame

    nonisolated static var envoyBlackFlame: LinearGradient {

        LinearGradient(
            colors: [
                .envoyVoid,
                .arcaneAbyss,
                .arcaneShadow,
                .infernalCrimson,
            ],
            startPoint: .bottom,
            endPoint: .top
        )
    }

    // MARK: - Gameplay

    nonisolated static var envoyHealth: LinearGradient {

        LinearGradient(
            colors: [
                .maroon,
                .envoyHealth,
                .envoyDanger,
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    nonisolated static var envoyEnergy: LinearGradient {

        LinearGradient(
            colors: [
                .emberRed,
                .envoyEnergy,
                .moltenGold,
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    nonisolated static var envoyMana: LinearGradient {

        LinearGradient(
            colors: [
                .arcaneShadow,
                .envoyMana,
                .arcaneLight,
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    // MARK: - Decorative Divider

    nonisolated static var envoyStudioShade: LinearGradient {
        LinearGradient(
            colors: [.envoyVoid.opacity(0.6), .clear, .envoyVoid.opacity(0.8)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    nonisolated static var envoyDivider: LinearGradient {

        LinearGradient(
            colors: [
                .clear,
                .envoyGold.opacity(0.65),
                .clear,
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
    }
}

// MARK: - Global Radial Gradients

extension RadialGradient {

    nonisolated static var envoyAmbient: RadialGradient {

        RadialGradient(
            colors: [
                .flameOrange.opacity(0.08),
                .clear,
            ],
            center: .center,
            startRadius: 0,
            endRadius: 600
        )
    }

    nonisolated static var envoyInfernalGlow: RadialGradient {

        RadialGradient(
            colors: [
                .infernalHellfire.opacity(0.35),
                .infernalAbyss.opacity(0.15),
                .clear,
            ],
            center: .center,
            startRadius: 0,
            endRadius: 400
        )
    }

    nonisolated static var envoyDivineGlow: RadialGradient {

        RadialGradient(
            colors: [
                .divineLight.opacity(0.3),
                .divineBlue.opacity(0.1),
                .clear,
            ],
            center: .center,
            startRadius: 0,
            endRadius: 400
        )
    }

    nonisolated static var envoyArcaneGlow: RadialGradient {

        RadialGradient(
            colors: [
                .arcaneFusion.opacity(0.25),
                .arcaneShadow.opacity(0.1),
                .clear,
            ],
            center: .center,
            startRadius: 0,
            endRadius: 400
        )
    }
}

// MARK: - Menu Theme

nonisolated enum EnvoyMenuTheme {

    static let gold = Color.envoyGold
    static let muted = Color.envoyMuted
    static let surface = Color.envoySurface

    static let background = Color.envoyBackground
    static let elevated = Color.envoyElevated
    static let border = Color.envoyBorder

    static let primary = Color.envoyTextPrimary
    static let secondary = Color.envoyTextSecondary
    static let disabled = Color.envoyTextDisabled

    static let accent = Color.envoyAccent
    static let selection = Color.envoySelection

    static let success = Color.envoySuccess
    static let warning = Color.envoyWarning
    static let danger = Color.envoyDanger
}

#Preview {
    StartView()
}
