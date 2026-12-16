//
//  LevelDefinition.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import CoreGraphics
import Foundation

nonisolated struct LevelDefinition: Codable, Identifiable, Sendable {

    let version: Int
    let id: String
    let name: String

    let width: CGFloat
    let height: CGFloat

    let backgroundColor: String
    let groundColor: String

    let grid: LevelGrid
    let player: LevelPlayer
    let camera: LevelCamera

    let objects: [LevelObject]

    var worldSize: CGSize {
        CGSize(width: width, height: height)
    }
}

// MARK: - Grid

nonisolated struct LevelGrid: Codable, Sendable {

    let enabled: Bool
    let size: CGFloat
    let color: String
    let opacity: CGFloat
}

// MARK: - Player

nonisolated struct LevelPlayer: Codable, Sendable {

    let spawnX: CGFloat
    let spawnY: CGFloat

    let width: CGFloat
    let height: CGFloat

    let movementSpeed: CGFloat
    let boundaryPadding: CGFloat

    let idleAnimation: Bool

    var spawnPosition: CGPoint {
        CGPoint(x: spawnX, y: spawnY)
    }
}

// MARK: - Camera

nonisolated struct LevelCamera: Codable, Sendable {

    let scale: CGFloat

    let offsetX: CGFloat
    let offsetY: CGFloat

    let followSpeed: CGFloat
}

// MARK: - Object Type

nonisolated enum LevelObjectType: String, Codable, Sendable {

    case rectangle
    case circle
    case ellipse
}

// MARK: - Object

nonisolated struct LevelObject: Codable, Identifiable, Sendable {

    let id: String
    let type: LevelObjectType

    let x: CGFloat
    let y: CGFloat

    let width: CGFloat
    let height: CGFloat

    let fillColor: String
    let fillOpacity: CGFloat

    let strokeColor: String
    let strokeOpacity: CGFloat

    let lineWidth: CGFloat

    let depthSorted: Bool
    let zPosition: CGFloat

    var position: CGPoint {
        CGPoint(x: x, y: y)
    }

    var size: CGSize {
        CGSize(width: width, height: height)
    }
}
