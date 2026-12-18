// swift-tools-version: 6.2
import PackageDescription

// Headless test harness for the exact music and resource files used by the iOS app.
let package = Package(
    name: "EnvoyAudioCore",
    platforms: [.macOS(.v15), .iOS(.v17)],
    targets: [
        .target(name: "EnvoyAudioCore", path: "Envoy of Above/Models",
                exclude: ["ArtworkConfiguration.swift",
                          "ArtworkExportError.swift",
                          "ArtworkMasks.swift",
                          "ArtworkPreset.swift",
                          "ArtworkRenderMode.swift",
                          "ColorExtension.swift",
                          "CombatManager.swift",
                          "EnvoyGameMenu.swift",
                          "IconEditor.swift", "IconWorkspace.swift",
                          "MetalArtworkParameters.swift",
                          "MetalArtworkRenderer.swift",
                          "StudioPanel.swift",
                          "VectorIcon.swift",
                          "VectorIconRenderer.swift"],
                sources: ["GameJSON.swift", "Campaign.swift", "PlayerArtwork.swift", "GameMusic.swift", "CardDefinition.swift",
                          "LevelDefinition.swift", "DungeonEncounters.swift", "BossProfile.swift", "AttackDefinition.swift"]),
        .testTarget(
            name: "EnvoyAudioTests",
            dependencies: ["EnvoyAudioCore"],
            path: ".",
            exclude: ["Envoy of Above.xcodeproj", "README.md", "SOURCES.md", "Validation", "Envoy of Above/AI",
                      "Envoy of Above/Components", "Envoy of Above/Models", "Envoy of Above/Scene",
                      "Envoy of Above/Views", "Envoy of Above/Assets.xcassets",
                      "Envoy of Above/metalShader", "Envoy of Above/Envoy_of_AboveApp.swift"],
            sources: ["Tests/EnvoyAudioTests", "Envoy of Above/Spirit"],
            resources: [.process("Envoy of Above/Ressource")]
        )
    ]
)
