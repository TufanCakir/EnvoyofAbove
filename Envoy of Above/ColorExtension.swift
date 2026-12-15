//
//  ColorExtension.swift
//  Phantom Form
//
//  Created by Tufan Cakir on 12.12.26.
//

import SwiftUI

extension Color {

    // MARK: - Background Color

    nonisolated static let backgroundColor = Color(hex: "#000000")

    // MARK: - Text Color

    nonisolated static let maroon = Color(hex: "#800000")
    nonisolated static let divineWhite = Color(hex: "#FFFFFF")

    // MARK: - HEX Initializer

    nonisolated init(hex: String) {
        let cleaned =
            hex
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "#", with: "")

        guard
            [6, 8].contains(cleaned.count),
            let value = UInt64(cleaned, radix: 16)
        else {
            self = .black
            return
        }

        let red: Double
        let green: Double
        let blue: Double
        let alpha: Double

        switch cleaned.count {
        case 8:
            red = Double((value >> 24) & 0xFF) / 255
            green = Double((value >> 16) & 0xFF) / 255
            blue = Double((value >> 8) & 0xFF) / 255
            alpha = Double(value & 0xFF) / 255

        default:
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
}

// MARK: - Ghost Gradients

extension LinearGradient {

    nonisolated static var envoyOfAboveBackground: LinearGradient {
        LinearGradient(
            colors: [.backgroundColor, .maroon],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    nonisolated static var envoyOfAboveText: LinearGradient {
        LinearGradient(
            colors: [.divineWhite, .maroon],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

#Preview {
    ContentView()
}
