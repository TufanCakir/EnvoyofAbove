//
//  PlayerArtwork.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 17.12.26.
//

import Foundation

nonisolated struct PlayerArtwork: Codable, Equatable {
    enum Part: String, Codable {
        case crown, cape, shoulder
    }

    struct Layer: Codable, Equatable {
        let paint: String?
        let points: [CGPoint]?
        let seal: [CGFloat]?
        let mirror: Bool?
        let curve: Bool?
        let part: Part?
    }

    var colors: [String: [String]]
    var crown, cape, shoulder: Bool
    let seal, lowerBody, torso, head: [Layer]

    static func read(_ data: Data) throws -> Self {
        guard data.count <= 1_048_576 else {
            throw CocoaError(.fileReadTooLarge)
        }
        let artwork = try JSONDecoder().decode(Self.self, from: data)
        let invalid = CocoaError(.fileReadCorruptFile)
        guard (1...128).contains(artwork.colors.count) else { throw invalid }
        for (name, stops) in artwork.colors {
            guard !name.isEmpty, (1...12).contains(stops.count),
                stops.allSatisfy({
                    $0.utf8.count == 7 && $0.first == "#"
                        && $0.dropFirst().allSatisfy(\.isHexDigit)
                })
            else { throw invalid }
        }
        for layers in [
            artwork.seal, artwork.lowerBody, artwork.torso, artwork.head,
        ] {
            guard (1...256).contains(layers.count) else { throw invalid }
            for layer in layers {
                if let stamp = layer.seal {
                    guard stamp.count == 3, (0.1...100).contains(stamp[2]),
                        stamp.allSatisfy({ abs($0) <= 1024 }),
                        layer.points == nil, layer.paint == nil
                    else { throw invalid }
                } else {
                    guard let key = layer.paint, artwork.colors[key] != nil,
                        let points = layer.points,
                        (3...128).contains(points.count),
                        points.allSatisfy({
                            abs($0.x) <= 1024 && abs($0.y) <= 1024
                        }),
                        layer.curve != true || points.count == 6
                    else { throw invalid }
                }
            }
        }
        // Seals are reusable shapes, never nested instances of themselves.
        guard artwork.seal.allSatisfy({ $0.seal == nil }) else { throw invalid }
        return artwork
    }

    func data() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
        return try encoder.encode(self)
    }
}
