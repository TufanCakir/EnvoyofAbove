//
//  VectorIconRenderer.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 16.12.26.
//

import Metal
import SpriteKit
import SwiftUI

@MainActor
private final class IconSwatches {
    private let queue = MTLCreateSystemDefaultDevice()?.makeCommandQueue()
    private lazy var pipeline: MTLComputePipelineState? = {
        guard let device = queue?.device,
            let function = device.makeDefaultLibrary()?.makeFunction(
                name: "iconSwatch"
            )
        else { return nil }
        return try? device.makeComputePipelineState(function: function)
    }()
    private var images: [String: Image] = [:]

    func image(_ paint: IconPaint) -> Image? {
        let materials: [IconMaterial] = [
            .gold, .silver, .iron, .crystal, .cloth, .hellfire,
        ]
        guard let index = materials.firstIndex(of: paint.material) else {
            return nil
        }
        let key =
            paint.material == .hellfire ? paint.look : paint.material.rawValue
        if let image = images[key] { return image }
        let side = 256
        let count = side * side * 4
        guard let pipeline, let queue,
            let output = queue.device.makeBuffer(
                length: count,
                options: .storageModeShared
            ),
            let command = queue.makeCommandBuffer(),
            let encoder = command.makeComputeCommandEncoder()
        else { return nil }
        let look = ArtworkLook(rawValue: paint.look) ?? .hellfire
        let settings = look.settings
        var params = SIMD4<Float>(
            Float(settings.temperature),
            Float(settings.intensity),
            Float(settings.saturation),
            look == .black ? 1 : 0
        )
        var kind = UInt32(index)
        encoder.setComputePipelineState(pipeline)
        encoder.setBuffer(output, offset: 0, index: 0)
        encoder.setBytes(&params, length: 16, index: 1)
        encoder.setBytes(&kind, length: 4, index: 2)
        encoder.dispatchThreadgroups(
            MTLSize(width: side / 8, height: side / 8, depth: 1),
            threadsPerThreadgroup: MTLSize(width: 8, height: 8, depth: 1)
        )
        encoder.endEncoding()
        command.commit()
        command.waitUntilCompleted()
        guard command.status == .completed,
            let provider = CGDataProvider(
                data: Data(bytes: output.contents(), count: count) as CFData
            ),
            let bitmap = CGImage(
                width: side,
                height: side,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: side * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo(
                    rawValue: CGImageAlphaInfo.premultipliedLast.rawValue
                ),
                provider: provider,
                decode: nil,
                shouldInterpolate: true,
                intent: .defaultIntent
            )
        else { return nil }
        let image = Image(decorative: bitmap, scale: 1)
        images[key] = image
        return image
    }
}

@MainActor
final class VectorIconRenderer {
    static let shared = VectorIconRenderer()
    private let swatches = IconSwatches()
    private var documents: [String: VectorIcon] = [:]
    private var textures: [String: SKTexture] = [:]
    private var images: [String: UIImage] = [:]

    func load(_ id: String) throws -> VectorIcon {
        if let icon = documents[id] { return icon }
        guard let url = Bundle.main.url(forResource: id, withExtension: "json")
        else {
            throw CocoaError(.fileNoSuchFile)
        }
        let icon = try decode(Data(contentsOf: url))
        guard icon.id == id else { throw CocoaError(.fileReadCorruptFile) }
        documents[id] = icon
        return icon
    }

    func decode(_ data: Data) throws -> VectorIcon {
        guard data.count <= 8_000_000 else {
            throw CocoaError(.fileReadTooLarge)
        }
        return try JSONDecoder().decode(VectorIcon.self, from: data).validated()
    }

    func texture(for id: String) throws -> SKTexture {
        if let texture = textures[id] { return texture }
        let texture = SKTexture(image: try image(for: id))
        textures[id] = texture
        return texture
    }

    func image(for id: String) throws -> UIImage {
        if let image = images[id] { return image }
        let image = try rasterize(load(id))
        images[id] = image
        return image
    }

    func rasterize(_ icon: VectorIcon) throws -> UIImage {
        let side = CGFloat(icon.size)
        let renderer = ImageRenderer(
            content: IconCanvas(icon: icon).frame(width: side, height: side)
        )
        renderer.scale = 1
        guard let image = renderer.uiImage else {
            throw CocoaError(.fileWriteUnknown)
        }
        return image
    }

    func draw(_ icon: VectorIcon, in context: GraphicsContext, side: CGFloat) {
        var g = context
        g.scaleBy(x: side / 64, y: side / 64)
        for layer in icon.layers where layer.visible {
            var group = g
            group.opacity = layer.opacity
            group.drawLayer { layerContext in
                for shape in layer.shapes where shape.visible {
                    var item = layerContext
                    item.concatenate(shape.transform)
                    item.opacity = shape.paint.opacity
                    render(shape, in: item)
                }
            }
        }
    }

    private func render(_ shape: IconShape, in g: GraphicsContext) {
        let path = shape.geometry
        let p = shape.paint
        let box = path.boundingRect
        let gradient = Gradient(colors: [
            IconPaint.color(p.fill), IconPaint.color(p.end),
        ])
        let shading: GraphicsContext.Shading
        switch p.material {
        case .linear:
            shading = .linearGradient(
                gradient,
                startPoint: box.origin,
                endPoint: CGPoint(x: box.maxX, y: box.maxY)
            )
        case .radial:
            shading = .radialGradient(
                gradient,
                center: CGPoint(x: box.midX, y: box.midY),
                startRadius: 0,
                endRadius: max(0.01, max(box.width, box.height) / 2)
            )
        default:
            if let image = swatches.image(p) {
                shading = .tiledImage(
                    image,
                    origin: box.origin,
                    scale: max(1, max(box.width, box.height)) / 256
                )
            } else {
                shading = .color(IconPaint.color(p.fill))
            }
        }
        if !shape.open && p.filled { g.fill(path, with: shading) }
        if p.width > 0 {
            g.stroke(
                path,
                with: shape.open && p.material != .solid
                    ? shading : .color(IconPaint.color(p.stroke)),
                style: StrokeStyle(
                    lineWidth: p.width,
                    lineCap: .round,
                    lineJoin: .round
                )
            )
        }
    }
}

struct IconCanvas: View {
    let icon: VectorIcon

    var body: some View {
        Canvas { context, size in
            VectorIconRenderer.shared.draw(
                icon,
                in: context,
                side: min(size.width, size.height)
            )
        }
    }
}

struct GameIcon: View {
    let id: String

    var body: some View {
        if let image = try? VectorIconRenderer.shared.image(for: id) {
            Image(uiImage: image).resizable().scaledToFit()
        }
    }
}
