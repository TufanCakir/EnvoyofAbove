//
//  PlayerArtwork.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 17.12.26.
//

import Foundation

// A solid paint uses the same hex string as dungeon sprites. Arrays add gradient stops.
nonisolated struct ArtworkColors: Codable, Equatable {
    var stops: [String: [String]]

    private enum Paint: Codable {
        case solid(String)
        case gradient([String])

        init(from decoder: Decoder) throws {
            let value = try decoder.singleValueContainer()
            if let hex = try? value.decode(String.self) {
                self = .solid(hex)
            } else {
                self = .gradient(try value.decode([String].self))
            }
        }

        func encode(to encoder: Encoder) throws {
            var value = encoder.singleValueContainer()
            switch self {
            case .solid(let hex): try value.encode(hex)
            case .gradient(let stops): try value.encode(stops)
            }
        }
    }

    init(from decoder: Decoder) throws {
        stops = try [String: Paint](from: decoder).mapValues { paint in
            switch paint {
            case .solid(let hex): [hex]
            case .gradient(let stops): stops
            }
        }
    }

    func encode(to encoder: Encoder) throws {
        try stops.mapValues { stops in
            stops.count == 1 ? Paint.solid(stops[0]) : .gradient(stops)
        }.encode(to: encoder)
    }
}

nonisolated struct PlayerArtwork: Codable, Equatable {
    enum Part: String, Codable {
        case crown, cape, shoulder
    }

    enum Group: String, Codable {
        case lowerBody, torso, head, walk, front, back, sideHead, backHead,
            badge, backBadge
    }

    struct Layer: Codable, Equatable {
        let paint: String
        var points: [CGPoint]
        let group: Group?
        let opacity: Double?
        let mirror: Bool?
        let curve: Bool?
        let part: Part?

        func scaled(from size: CGSize, to target: CGSize) -> Self {
            var layer = self
            layer.points = points.map {
                CGPoint(
                    x: $0.x / size.width * target.width,
                    y: $0.y / size.height * target.height
                )
            }
            return layer
        }
    }

    let size: CGSize
    private var palette: ArtworkColors
    var colors: [String: [String]] {
        get { palette.stops }
        set { palette.stops = newValue }
    }

    private enum CodingKeys: String, CodingKey {
        case size, crown, cape, shoulder, layers
        case palette = "colors"
    }
    var crown, cape, shoulder: Bool
    var layers: [Layer]

    // Earlier Studio exports used centered coordinates and separate arrays per body part.
    static func studioArtwork(_ data: Data, base: Self?) throws -> Self {
        guard data.count <= 1_048_576 else {
            throw CocoaError(.fileReadTooLarge)
        }
        guard let base,
            var object = try JSONSerialization.jsonObject(with: data)
                as? [String: Any],
            object["layers"] == nil,
            let seal = object["seal"] as? [[String: Any]]
        else { return try read(data) }

        let invalid = CocoaError(.fileReadCorruptFile)
        var layers: [[String: Any]] = []
        for group in ["lowerBody", "torso", "head"] {
            guard let parts = object[group] as? [[String: Any]], !parts.isEmpty
            else { throw invalid }
            for part in parts {
                let stamp = part["seal"] as? [Double]
                let transform = stamp ?? [0, 0, 1]
                guard transform.count == 3 else { throw invalid }
                for var layer in stamp == nil ? [part] : seal {
                    guard layers.count < 512,
                        let points = layer["points"] as? [[Double]],
                        points.count <= 128
                    else { throw invalid }
                    layer["points"] = try points.map { point -> [Double] in
                        guard point.count == 2 else { throw invalid }
                        return [
                            160 + transform[0] + point[0] * transform[2],
                            transform[1] + point[1] * transform[2],
                        ]
                    }
                    layer["group"] = group
                    layer["mirror"] = part["mirror"]
                    layer["part"] = part["part"]
                    layers.append(layer)
                }
            }
        }
        object["size"] = [320, 480]
        object["layers"] = layers
        var result = try read(JSONSerialization.data(withJSONObject: object))
        // Imported palettes may predate the accessory layers inherited from the current base.
        let accessories = base.layers.filter {
            $0.group != .lowerBody && $0.group != .torso && $0.group != .head
        }.map { $0.scaled(from: base.size, to: result.size) }
        for layer in accessories where result.colors[layer.paint] == nil {
            result.colors[layer.paint] = base.colors[layer.paint]
        }
        result.layers += accessories
        return try read(result.data())
    }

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
        guard (1...2048).contains(artwork.size.width),
            (1...2048).contains(artwork.size.height),
            (1...512).contains(artwork.layers.count)
        else { throw invalid }
        for layer in artwork.layers {
            guard artwork.colors[layer.paint] != nil,
                (0...1).contains(layer.opacity ?? 1),
                (3...128).contains(layer.points.count),
                layer.points.allSatisfy({
                    (0...artwork.size.width).contains($0.x)
                        && (0...artwork.size.height).contains($0.y)
                }), layer.curve != true || layer.points.count == 6
            else { throw invalid }
        }
        return artwork
    }

    func data() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .prettyPrinted]
        return try encoder.encode(self)
    }
}
