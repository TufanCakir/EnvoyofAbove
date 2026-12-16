//
//  LevelLoader.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import Foundation

nonisolated enum LevelLoader {

    enum LevelError: LocalizedError {

        case fileNotFound(String)
        case unsupportedVersion(Int)
        case invalidData(String)

        var errorDescription: String? {
            switch self {

            case .fileNotFound(let name):
                "Level not found: \(name)"

            case .unsupportedVersion(let version):
                "Unsupported level version: \(version)"

            case .invalidData(let reason):
                "Invalid level: \(reason)"
            }
        }
    }

    // MARK: - Bundle

    static func load(
        _ name: String,
        bundle: Bundle = .main
    ) throws -> LevelDefinition {

        let url =
            bundle.url(
                forResource: name,
                withExtension: "json",
                subdirectory: "Levels"
            )
            ?? bundle.url(
                forResource: name,
                withExtension: "json"
            )

        guard let url else {
            throw LevelError.fileNotFound(name)
        }

        return try load(from: url)
    }

    // MARK: - URL

    static func load(
        from url: URL
    ) throws -> LevelDefinition {

        let data = try Data(contentsOf: url)

        return try decode(data)
    }

    // MARK: - Decode

    static func decode(
        _ data: Data
    ) throws -> LevelDefinition {

        let level = try JSONDecoder().decode(
            LevelDefinition.self,
            from: data
        )

        try validate(level)

        return level
    }

    // MARK: - Validation

    static func validate(
        _ level: LevelDefinition
    ) throws {

        guard level.version == 1 else {
            throw LevelError.unsupportedVersion(
                level.version
            )
        }

        guard level.width.isFinite,
            level.height.isFinite,
            level.width > 0,
            level.height > 0,
            level.width <= 100_000,
            level.height <= 100_000
        else {

            throw LevelError.invalidData("World size")
        }

        guard level.grid.size.isFinite,
            level.grid.size >= 1
        else {

            throw LevelError.invalidData("Grid size")
        }

        guard level.player.width.isFinite,
            level.player.height.isFinite,
            level.player.width > 0,
            level.player.height > 0,
            level.player.spawnX.isFinite,
            level.player.spawnY.isFinite,
            level.player.movementSpeed.isFinite,
            level.player.movementSpeed >= 0,
            level.player.boundaryPadding.isFinite,
            level.player.boundaryPadding >= 0
        else {

            throw LevelError.invalidData("Player")
        }

        guard level.camera.scale.isFinite,
            level.camera.scale > 0,
            level.camera.offsetX.isFinite,
            level.camera.offsetY.isFinite,
            level.camera.followSpeed.isFinite,
            level.camera.followSpeed >= 0
        else {

            throw LevelError.invalidData("Camera")
        }

        guard level.objects.count <= 10_000 else {
            throw LevelError.invalidData("Object limit")
        }

        var identifiers = Set<String>()

        for object in level.objects {

            guard identifiers.insert(object.id).inserted else {
                throw LevelError.invalidData(
                    "Duplicate object: \(object.id)"
                )
            }

            guard object.x.isFinite,
                object.y.isFinite,
                object.width.isFinite,
                object.height.isFinite,
                object.width > 0,
                object.height > 0,
                object.lineWidth.isFinite,
                object.lineWidth >= 0,
                object.zPosition.isFinite
            else {

                throw LevelError.invalidData(
                    object.id
                )
            }
        }
    }
}
