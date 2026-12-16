//
//  MetalArtworkRenderer.swift
//  Envoy of Above
//
//  Created by Tufan Cakir on 15.12.26.
//

import CoreGraphics
import ImageIO
import Metal
import UniformTypeIdentifiers

actor MetalArtworkRenderer {
    static let shared = MetalArtworkRenderer()

    private enum Pass: String, CaseIterable {
        case artworkScene, extractHighlights, blurHorizontal, blurVertical,
            finishArtwork
        case contourSeeds, jumpFlood, signedDistance
    }

    private struct Engine {
        let device: MTLDevice
        let queue: MTLCommandQueue
        let passes: [Pass: MTLComputePipelineState]

        init() throws {
            guard let gpu = MTLCreateSystemDefaultDevice(),
                let queue = gpu.makeCommandQueue(),
                let library = gpu.makeDefaultLibrary()
            else { throw ArtworkExportError.metalUnavailable }
            device = gpu
            self.queue = queue
            precondition(MemoryLayout<MetalArtworkParameters>.stride == 160)
            var pipelines: [Pass: MTLComputePipelineState] = [:]
            for pass in Pass.allCases {
                guard let function = library.makeFunction(name: pass.rawValue)
                else {
                    throw ArtworkExportError.metalUnavailable
                }
                pipelines[pass] = try gpu.makeComputePipelineState(
                    function: function
                )
            }
            passes = pipelines
        }
    }

    private struct Targets {
        let size: CGSize
        let scene, bright, temporary, output: MTLTexture
        let distance: MTLTexture
        let titleDistance: MTLTexture
        var flood: (MTLTexture, MTLTexture)?
        var masks: ArtworkMasks?
        var sceneKey: MetalArtworkParameters?
        var bloomKey: SIMD3<Float>?

        init(_ gpu: MTLDevice, size: CGSize) throws {
            self.size = size
            func texture(
                divisor: Int,
                output: Bool = false,
                format: MTLPixelFormat = .rgba16Float
            ) throws -> MTLTexture {
                let descriptor = MTLTextureDescriptor.texture2DDescriptor(
                    pixelFormat: output ? .rgba8Unorm : format,
                    width: (Int(size.width) + divisor - 1) / divisor,
                    height: (Int(size.height) + divisor - 1) / divisor,
                    mipmapped: false
                )
                descriptor.storageMode = output ? .shared : .private
                descriptor.usage =
                    output ? .shaderWrite : [.shaderRead, .shaderWrite]
                guard let target = gpu.makeTexture(descriptor: descriptor)
                else {
                    throw ArtworkExportError.renderingFailed
                }
                return target
            }
            let divisor = max(size.width, size.height) > 1536 ? 2 : 1

            // Signed Distance Fields
            distance = try texture(divisor: divisor, format: .r16Float)
            titleDistance = try texture(divisor: divisor, format: .r16Float)

            // HDR Scene
            scene = try texture(divisor: 1)

            // Bloom
            bright = try texture(divisor: 4)
            temporary = try texture(divisor: 4)

            // Final Output
            output = try texture(divisor: 1, output: true)
        }
    }

    private var engine: Engine?
    private var preview: Targets?
    private var waiting: [CheckedContinuation<Void, Never>] = []
    private var busy = false

    // Actor methods can reenter at GPU completion. Serialize access to the scratch textures.
    private func acquire() async {
        if busy {
            await withCheckedContinuation { waiting.append($0) }
        } else {
            busy = true
        }
    }

    private func release() {
        if waiting.isEmpty {
            busy = false
        } else {
            waiting.removeFirst().resume()
        }
    }

    func image(_ config: ArtworkConfiguration, size: CGSize) async throws
        -> CGImage
    {
        await acquire()
        defer { release() }
        return try await draw(config, size: size, cache: true)
    }

    func png(_ config: ArtworkConfiguration) async throws -> Data {
        await acquire()
        defer { release() }
        var snapshot = config
        if snapshot.preset == .appIcon {
            snapshot.transparentBackground = false
        }
        let image = try await draw(
            snapshot,
            size: snapshot.preset.size,
            cache: false
        )
        let data = NSMutableData()
        guard
            let destination = CGImageDestinationCreateWithData(
                data,
                UTType.png.identifier as CFString,
                1,
                nil
            )
        else { throw ArtworkExportError.encodingFailed }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else {
            throw ArtworkExportError.encodingFailed
        }
        return data as Data
    }

    private func draw(_ c: ArtworkConfiguration, size: CGSize, cache: Bool)
        async throws -> CGImage
    {
        try Task.checkCancellation()
        guard (1...4096).contains(size.width), (1...4096).contains(size.height),
            size.width.rounded() == size.width,
            size.height.rounded() == size.height
        else {
            throw ArtworkExportError.invalidResolution
        }
        if engine == nil { engine = try Engine() }
        guard let engine else { throw ArtworkExportError.metalUnavailable }
        if preview?.size != size { preview = nil }
        var targets = try preview ?? Targets(engine.device, size: size)
        let layout = ArtworkMasks.Layout(c)
        let updateGeometry = targets.masks?.layout != layout
        if updateGeometry {
            targets.sceneKey = nil
            targets.masks = try ArtworkMasks(
                device: engine.device,
                size: size,
                layout: layout
            )
        }
        preview = nil
        guard let masks = targets.masks,
            let buffer = engine.queue.makeCommandBuffer()
        else {
            throw ArtworkExportError.renderingFailed
        }
        var uniforms = MetalArtworkParameters(c)
        var jump: UInt32 = 0
        func encode(_ pass: Pass, _ output: MTLTexture, _ inputs: MTLTexture...)
            throws
        {
            guard let pipeline = engine.passes[pass],
                let encoder = buffer.makeComputeCommandEncoder()
            else {
                throw ArtworkExportError.renderingFailed
            }
            encoder.label = pass.rawValue
            encoder.setComputePipelineState(pipeline)
            encoder.setTexture(output, index: 0)
            for (slot, input) in inputs.enumerated() {
                encoder.setTexture(input, index: slot + 1)
            }
            if pass == .jumpFlood {
                encoder.setBytes(
                    &jump,
                    length: MemoryLayout<UInt32>.stride,
                    index: 0
                )
            } else if pass != .contourSeeds && pass != .signedDistance {
                encoder.setBytes(
                    &uniforms,
                    length: MemoryLayout<MetalArtworkParameters>.stride,
                    index: 0
                )
            }
            let width = pipeline.threadExecutionWidth
            let height = min(8, pipeline.maxTotalThreadsPerThreadgroup / width)
            encoder.dispatchThreadgroups(
                MTLSize(
                    width: (output.width + width - 1) / width,
                    height: (output.height + height - 1) / height,
                    depth: 1
                ),
                threadsPerThreadgroup: MTLSize(
                    width: width,
                    height: height,
                    depth: 1
                )
            )
            encoder.endEncoding()
        }
        func generateDistanceField(
            mask: MTLTexture,
            field: MTLTexture
        ) throws {

            if targets.flood == nil {

                let descriptor =
                    MTLTextureDescriptor.texture2DDescriptor(
                        pixelFormat: .rg16Float,
                        width: field.width,
                        height: field.height,
                        mipmapped: false
                    )

                descriptor.storageMode = .private
                descriptor.usage = [.shaderRead, .shaderWrite]

                guard
                    let a = engine.device.makeTexture(
                        descriptor: descriptor
                    ),
                    let b = engine.device.makeTexture(
                        descriptor: descriptor
                    )
                else {
                    throw ArtworkExportError.renderingFailed
                }

                targets.flood = (a, b)
            }

            guard var (source, destination) = targets.flood else {
                throw ArtworkExportError.renderingFailed
            }

            // Pass 1: Detect geometry contours.

            try encode(
                .contourSeeds,
                source,
                mask
            )

            // Pass 2: Jump Flood Algorithm.

            jump = 1

            while jump < max(field.width, field.height) {
                jump *= 2
            }

            repeat {

                jump = max(1, jump / 2)

                try encode(
                    .jumpFlood,
                    destination,
                    source
                )

                swap(&source, &destination)

            } while jump > 1

            // Pass 3: Generate signed distance field.

            try encode(
                .signedDistance,
                field,
                source,
                mask
            )
        }

        // MARK: - Geometry Processing

        if updateGeometry {

            if c.showLogo {

                try generateDistanceField(
                    mask: masks.sigil,
                    field: targets.distance
                )
            }

            if c.showTitle && !c.title.isEmpty {

                try generateDistanceField(
                    mask: masks.title,
                    field: targets.titleDistance
                )
            }
        }
        // MARK: - Scene Rendering

        if uniforms.sceneKey != targets.sceneKey {

            try encode(
                .artworkScene,
                targets.scene,
                targets.distance,
                masks.title,
                targets.titleDistance
            )

            targets.sceneKey = uniforms.sceneKey
            targets.bloomKey = nil
        }

        // MARK: - HDR Bloom

        if c.effects.bloom > 0 && targets.bloomKey != uniforms.bloomKey {

            targets.bloomKey = uniforms.bloomKey

            try encode(
                .extractHighlights,
                targets.bright,
                targets.scene,
                masks.title
            )

            try encode(
                .blurHorizontal,
                targets.temporary,
                targets.bright
            )

            try encode(
                .blurVertical,
                targets.bright,
                targets.temporary
            )
        }

        // MARK: - Final Composition

        try encode(
            .finishArtwork,
            targets.output,
            targets.scene,
            targets.bright
        )

        try Task.checkCancellation()

        if c.effects.bloom > 0 && targets.bloomKey != uniforms.bloomKey {
            targets.bloomKey = uniforms.bloomKey
            try encode(
                .extractHighlights,
                targets.bright,
                targets.scene,
                masks.title
            )
            try encode(.blurHorizontal, targets.temporary, targets.bright)
            try encode(.blurVertical, targets.bright, targets.temporary)
        }
        try encode(
            .finishArtwork,
            targets.output,
            targets.scene,
            targets.bright
        )
        try Task.checkCancellation()
        try await withCheckedThrowingContinuation {
            (done: CheckedContinuation<Void, Error>) in
            buffer.addCompletedHandler { command in
                if command.status == .completed {
                    done.resume()
                } else {
                    done.resume(
                        throwing: command.error
                            ?? ArtworkExportError.renderingFailed
                    )
                }
            }
            buffer.commit()
        }
        // Publish only completed passes, even if a newer request superseded this one.
        if cache { preview = targets }
        try Task.checkCancellation()
        return try readback(
            targets.output,
            transparent: c.transparentBackground
        )
    }

    // The final kernel already writes top-down, premultiplied sRGB bytes.
    private func readback(_ texture: MTLTexture, transparent: Bool) throws
        -> CGImage
    {
        let row = texture.width * 4
        var pixels = Data(count: row * texture.height)
        pixels.withUnsafeMutableBytes { bytes in
            if let address = bytes.baseAddress {
                texture.getBytes(
                    address,
                    bytesPerRow: row,
                    from: MTLRegionMake2D(0, 0, texture.width, texture.height),
                    mipmapLevel: 0
                )
            }
        }
        let alpha: CGImageAlphaInfo =
            transparent ? .premultipliedLast : .noneSkipLast
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
            let provider = CGDataProvider(data: pixels as CFData),
            let image = CGImage(
                width: texture.width,
                height: texture.height,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: row,
                space: space,
                bitmapInfo: CGBitmapInfo(rawValue: alpha.rawValue),
                provider: provider,
                decode: nil,
                shouldInterpolate: true,
                intent: .defaultIntent
            )
        else { throw ArtworkExportError.renderingFailed }
        return image
    }
}
