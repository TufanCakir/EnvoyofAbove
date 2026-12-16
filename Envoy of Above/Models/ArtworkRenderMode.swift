//
//  ArtworkRenderMode.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 15.12.26.
//

enum ArtworkRenderMode: String, CaseIterable, Identifiable {
    case artwork = "Artwork"
    case background = "Background"

    var id: String { rawValue }
}
