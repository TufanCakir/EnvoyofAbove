// swift-tools-version: 6.2
import PackageDescription

// Headless test harness for the exact DSP and export files used by the iOS app.
let package = Package(
    name: "EnvoyAudioCore",
    platforms: [.macOS(.v15), .iOS(.v17)],
    targets: [
        .target(name: "EnvoyAudioCore", path: "Envoy of Above/Models",
                exclude: ["EnvoyGameMenu.swift",
                          "ColorExtension.swift",
                          "EnvoyAudioEngine.swift",
                          "ArtworkConfiguration.swift",
                          "MetalArtworkRenderer.swift",
                          "MetalArtworkParameters.swift",
                          "StudioPanel.swift",
                          "ArtworkMasks.swift",
                          "ArtworkRenderMode.swift",
                          "ArtworkExportError.swift",
                          "ArtworkPreset.swift",
                          "PNGDocument.swift"],
                sources: ["EnvoyAnalysis.swift",
                          "EnvoyArrangement.swift",
                          "EnvoyAudioExport.swift",
                          "EnvoyAudioFusion.swift",
                          "EnvoyAudioLook.swift",
                          "EnvoyGameplay.swift",
                          "EnvoyMaster.swift",
                          "EnvoyMusicGenerator.swift",
                          "EnvoyScore.swift",
                          "EnvoySynthesis.swift"]),
        .testTarget(name: "EnvoyAudioTests", dependencies: ["EnvoyAudioCore"])
    ]
)
