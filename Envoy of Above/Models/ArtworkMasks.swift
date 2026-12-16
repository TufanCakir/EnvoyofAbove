//
//  ArtworkMasks.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 15.12.26.
//

import CoreText
import Metal
import SwiftUI

nonisolated struct ArtworkMasks {
    // Only the geometry participates in the cache key.
    struct Layout: Equatable {
        let logo: SIMD4<Double>?
        let title: String?
        let fontSize: Double

        init(_ c: ArtworkConfiguration) {
            logo =
                c.showLogo
                ? .init(
                    c.logoScale,
                    c.logoRotation,
                    c.logoOffsetX,
                    c.logoOffsetY
                ) : nil
            title = c.showTitle ? c.title : nil
            fontSize = c.showTitle ? c.titleScale : 0
        }
    }

    let layout: Layout
    let sigil: MTLTexture
    let title: MTLTexture

    init(device: MTLDevice, size: CGSize, layout: Layout) throws {
        self.layout = layout
        let unit = min(size.width, size.height)
        let side = (layout.logo?.x ?? 0) * unit
        let gap = layout.logo != nil && layout.title != nil ? unit * 0.025 : 0
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        let line = layout.title.map { value in
            let font = CTFontCreateWithName(
                "Georgia-Bold" as CFString,
                unit * layout.fontSize,
                nil
            )
            return CTLineCreateWithAttributedString(
                NSAttributedString(
                    string: value,
                    attributes: [
                        NSAttributedString.Key(kCTFontAttributeName as String):
                            font,
                        NSAttributedString.Key(
                            kCTForegroundColorFromContextAttributeName as String
                        ): true,
                        NSAttributedString.Key(kCTKernAttributeName as String):
                            unit * 0.008,
                    ]
                )
            )
        }
        let bounds =
            line.map { CTLineGetBoundsWithOptions($0, .useGlyphPathBounds) }
            ?? .zero
        let fit = min(1, (size.width - unit * 0.08) / max(1, bounds.width))
        let height = bounds.height * fit

        // Use top-left layout coordinates, then restore a y-up baseline for Core Text.
        func rasterize(_ enabled: Bool, draw: (CGContext) -> Void) throws
            -> MTLTexture
        {
            let w = enabled ? Int(size.width) : 1
            let h = enabled ? Int(size.height) : 1
            let descriptor = MTLTextureDescriptor.texture2DDescriptor(
                pixelFormat: .r8Unorm,
                width: w,
                height: h,
                mipmapped: false
            )
            descriptor.storageMode = .shared
            descriptor.usage = .shaderRead
            guard let texture = device.makeTexture(descriptor: descriptor),
                let context = CGContext(
                    data: nil,
                    width: w,
                    height: h,
                    bitsPerComponent: 8,
                    bytesPerRow: 0,
                    space: CGColorSpaceCreateDeviceGray(),
                    bitmapInfo: CGImageAlphaInfo.none.rawValue
                ),
                let bytes = context.data
            else { throw ArtworkExportError.renderingFailed }
            context.setFillColor(gray: 0, alpha: 1)
            context.fill(CGRect(x: 0, y: 0, width: w, height: h))
            context.translateBy(x: 0, y: CGFloat(h))
            context.scaleBy(x: 1, y: -1)
            context.setShouldAntialias(true)
            context.setFillColor(gray: 1, alpha: 1)
            if enabled { draw(context) }
            texture.replace(
                region: MTLRegionMake2D(0, 0, w, h),
                mipmapLevel: 0,
                withBytes: bytes,
                bytesPerRow: context.bytesPerRow
            )
            return texture
        }

        sigil = try rasterize(layout.logo != nil) { context in
            guard let logo = layout.logo else { return }
            context.translateBy(
                x: center.x + unit * logo.z,
                y: center.y - (height + gap) / 2 + unit * logo.w
            )
            context.rotate(by: logo.y * .pi / 180)
            let rect = CGRect(
                x: -side / 2,
                y: -side / 2,
                width: side,
                height: side
            )
            context.addPath(EnvoySigil().path(in: rect).cgPath)
            context.fillPath()
        }
        title = try rasterize(line != nil && !bounds.isEmpty) { context in
            guard let line else { return }
            context.translateBy(x: center.x, y: center.y + (side + gap) / 2)
            context.scaleBy(x: fit, y: -fit)
            context.textMatrix = .identity
            context.textPosition = CGPoint(x: -bounds.midX, y: -bounds.midY)
            CTLineDraw(line, context)
        }
    }
}
