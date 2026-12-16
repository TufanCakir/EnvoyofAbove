//
//  ArtworkPreset.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 15.12.26.
//

import SwiftUI

nonisolated enum ArtworkPreset: String, CaseIterable, Identifiable {

    case appIcon = "App Icon"
    case ultra = "Square 4K"
    case logo = "Logo"
    case square = "Square"
    case portrait = "Portrait"
    case landscape = "Landscape"
    case wallpaper = "Wallpaper"
    case banner = "Banner"

    var id: String { rawValue }

    var size: CGSize {

        switch self {

        case .appIcon:
            CGSize(width: 1024, height: 1024)

        case .ultra:
            CGSize(width: 4096, height: 4096)

        case .logo:
            CGSize(width: 2048, height: 2048)

        case .square:
            CGSize(width: 2048, height: 2048)

        case .portrait:
            CGSize(width: 1080, height: 1920)

        case .landscape:
            CGSize(width: 1920, height: 1080)

        case .wallpaper:
            CGSize(width: 1290, height: 2796)

        case .banner:
            CGSize(width: 2560, height: 1440)
        }
    }

    var resolution: String {
        "\(Int(size.width)) × \(Int(size.height))"
    }
}
