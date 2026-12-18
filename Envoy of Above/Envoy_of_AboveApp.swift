//
//  Envoy_of_AboveApp.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 15.12.26.
//

import SwiftUI

@main
@MainActor
struct Envoy_of_AboveApp: App {

    @Environment(\.scenePhase) private var scenePhase
    @State private var music = GameMusic()
    @State private var playerManager = PlayerManager()

    var body: some Scene {
        WindowGroup {
            StartView(music: music)
                .environment(playerManager)
                .environment(music)
                .task { await music.prepare() }
                .onChange(of: scenePhase, initial: true) { _, phase in
                    music.setActive(phase == .active)
                }
                .preferredColorScheme(.dark)
                .statusBarHidden(true)
                .persistentSystemOverlays(.hidden)
        }
    }
}
