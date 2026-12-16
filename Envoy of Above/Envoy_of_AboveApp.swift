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

    // MARK: - Environment

    @Environment(\.scenePhase)
    private var scenePhase

    // MARK: - Managers

    @State private var playerManager = PlayerManager()

    private let audio = EnvoyAudioEngine.shared

    // MARK: - Audio Settings

    @AppStorage("menuMusicEnabled")
    private var musicEnabled = true

    @AppStorage("menuMusicVolume")
    private var musicVolume = 0.5

    @AppStorage("menuMusicLook")
    private var musicLook: EnvoyAudioLook = .cinematic

    @AppStorage("envoy.audio.diskLimitMB")
    private var diskLimitMB = 256

    // MARK: - Scene

    var body: some Scene {

        WindowGroup {

            StartView()
                .environment(playerManager)

        }
        .onChange(of: scenePhase, initial: true) { _, phase in

            handleScenePhase(phase)

        }
        .onChange(of: musicEnabled) {

            syncAudioSettings()

        }
        .onChange(of: musicVolume) {

            syncAudioSettings()

        }
        .onChange(of: musicLook) {

            syncAudioSettings()

        }
        .onChange(of: diskLimitMB, initial: true) {

            configureAudioCache()

        }
    }

    // MARK: - Lifecycle

    private func handleScenePhase(_ phase: ScenePhase) {

        switch phase {

        case .active:

            activateApplication()

        case .inactive:

            break

        case .background:

            suspendApplication()

        @unknown default:

            break
        }
    }

    // MARK: - Activation

    private func activateApplication() {

        configureAudioCache()

        syncAudioSettings()

        audio.setBackgrounded(false)

        if musicEnabled {

            audio.prewarm()
        }
    }

    // MARK: - Suspension

    private func suspendApplication() {

        audio.setBackgrounded(true)
    }

    // MARK: - Audio Configuration

    private func syncAudioSettings() {

        let safeVolume =
            musicVolume.isFinite
            ? min(1, max(0, musicVolume))
            : 0.5

        audio.setBackgroundMusic(
            enabled: musicEnabled,
            volume: Float(safeVolume),
            look: musicLook
        )
    }

    // MARK: - Audio Cache

    private func configureAudioCache() {

        audio.setDiskLimit(diskLimitMB)
    }
}
