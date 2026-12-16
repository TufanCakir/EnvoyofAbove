//
//  StudioPanel.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 15.12.26.
//

enum StudioPanel: String, CaseIterable, Identifiable {
    case canvas = "Canvas"
    case background = "Scene"
    case sigil = "Sigil"
    case typography = "Text"
    case effects = "Look"

    var id: String { rawValue }
}

enum EffectPanel: String, CaseIterable, Identifiable {
    case grade = "Grade"
    case fire = "Fire"
    case edges = "Edge"
    case rock = "Rock"
    case bloom = "Bloom"
    case air = "Air"

    var id: String { rawValue }
}
