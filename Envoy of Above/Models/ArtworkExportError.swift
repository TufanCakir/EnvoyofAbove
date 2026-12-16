//
//  ArtworkExportError.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 15.12.26.
//

import Foundation

nonisolated enum ArtworkExportError: LocalizedError {

    case renderingFailed
    case encodingFailed
    case metalUnavailable
    case invalidResolution

    var errorDescription: String? {

        switch self {

        case .renderingFailed:
            "The artwork could not be rendered."

        case .encodingFailed:
            "The artwork could not be encoded as PNG."

        case .metalUnavailable:
            "Metal rendering is unavailable."

        case .invalidResolution:
            "The selected resolution is invalid."
        }
    }
}
