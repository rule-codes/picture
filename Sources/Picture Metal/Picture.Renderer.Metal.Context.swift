#if Metal && canImport(Metal)
    public import Metal
    public import Picture
    public import Shader
    public import Shader_Metal
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal {
        /// What pictures are drawn into on the GPU, and everything kept from one picture to the next: the buffers,
        /// the outlines, the layers' sheets, the images made for them, and the commands sent and not yet
        /// finished. It is held by one owner at a time and lent to each picture drawn: a value that is never
        /// copied, so no buffer is in two hands.
        public struct Context: ~Copyable {
            let setup: Setup
            let empty: any MTLBuffer
            var stores: Stores

            /// A context on the machine's GPU, or nil where it has none. It keeps up to `pixels` pixels of what
            /// the renderer in pure Swift draws for it, 2²⁵ without a count. With a `timing`, each kernel is sent
            /// alone and waited for, and its GPU time is counted there.
            public init?(keeping pixels: Cardinal? = nil, timing: Shader.Metal.Timing? = nil) {
                guard let gpu = Device.shared, let empty = gpu.device.makeBuffer(length: 16, options: .storageModeShared) else { return nil }
                var lanes: [any MTLCommandQueue] = []
                for _ in 0..<Images.lanes {
                    guard let queue = gpu.device.makeCommandQueue() else { return nil }
                    lanes.append(queue)
                }
                self.setup = Setup(gpu: gpu, lanes: lanes, timing: timing)
                self.empty = empty
                self.stores = Stores(keeping: pixels.map { Int(clamping: $0) } ?? Picture.Renderer.CPU.keeping)
            }
        }
    }

    extension Picture.Renderer.Metal.Context {
        /// The GPU the context draws on, for making the textures it draws into.
        public var device: any MTLDevice { setup.gpu.device }

        /// Lends the stores to one picture's drawing on the next queue in turn and takes them back when `body`
        /// ends; after a failure the commands encoded and not sent are let go of first.
        mutating func drawing<Made>(
            _ body: (inout Picture.Renderer.Metal.Drawing) throws(Picture.Renderer.Error) -> Made,
            done: @escaping @Sendable (UInt64, Picture.Renderer.Error.Device?) -> Void
        ) throws(Picture.Renderer.Error) -> Made {
            let queue = setup.gpu.queues[stores.turn % setup.gpu.queues.count]
            stores.turn += 1
            guard let commands = queue.makeCommandBuffer() else { throw .device(.init("makeCommandBuffer()")) }
            var lent = Picture.Renderer.Metal.Stores()
            swap(&lent, &stores)
            var drawing = Picture.Renderer.Metal.Drawing(setup, empty, stores: lent, on: queue, commands, done: done)
            do throws(Picture.Renderer.Error) {
                let made = try body(&drawing)
                stores = drawing.finish()
                return made
            } catch {
                drawing.abandon()
                stores = drawing.finish()
                throw error
            }
        }

        /// Encodes and sends the commands that draw a picture over a raster's pixels, and gives their number:
        /// once they have finished, landing them gives the raster drawn, as working pixels.
        mutating func rendered(
            _ picture: Picture,
            over raster: Raster<Picture.Pixel>,
            done: @escaping @Sendable (UInt64, Picture.Renderer.Error.Device?) -> Void
        ) throws(Picture.Renderer.Error) -> UInt64 {
            try drawing(
                { (drawing: inout Picture.Renderer.Metal.Drawing) throws(Picture.Renderer.Error) in
                    let canvas = try drawing.drawn(picture, over: raster)
                    let sent = try drawing.commit()
                    drawing.stores.flights[sent.flight]?.reply = .render(canvas)
                    return sent.flight
                },
                done: done
            )
        }

        /// Encodes and sends the commands that draw a picture over a raster's pixels and encode each pixel as
        /// `Pixel.BGRA(_:)` does, and gives their number: once they have finished, landing them gives
        /// the encoded raster.
        mutating func encoded(
            _ picture: Picture,
            over raster: Raster<Picture.Pixel>,
            done: @escaping @Sendable (UInt64, Picture.Renderer.Error.Device?) -> Void
        ) throws(Picture.Renderer.Error) -> UInt64 {
            try drawing(
                { (drawing: inout Picture.Renderer.Metal.Drawing) throws(Picture.Renderer.Error) in
                    let canvas = try drawing.drawn(picture, over: raster)
                    let encoded = try drawing.encoded(canvas)
                    let sent = try drawing.commit()
                    drawing.stores.flights[sent.flight]?.reply = .encode(canvas, encoded, width: raster.width, height: raster.height)
                    return sent.flight
                },
                done: done
            )
        }

        /// The parts left to the renderer in pure Swift since this was last asked, in the order they were met.
        mutating func left() -> [Picture.Renderer.Metal.Fallback] {
            let left = stores.left
            stores.left = []
            return left
        }

        /// Encodes and sends the commands that draw a picture over a background of `width` by `height` pixels and
        /// gives their number: once they have finished, landing them gives the raster, as working pixels or, `encoded`,
        /// each pixel encoded by the GPU as `Pixel.BGRA(_:)` encodes it.
        mutating func framed(
            _ picture: Picture,
            width: Cardinal,
            height: Cardinal,
            over background: Picture.Pixel,
            encoded: Bool,
            done: @escaping @Sendable (UInt64, Picture.Renderer.Error.Device?) -> Void
        ) throws(Picture.Renderer.Error) -> UInt64 {
            let box = Picture.Renderer.CPU.Box(left: 0, top: 0, right: Int(clamping: width), bottom: Int(clamping: height))
            guard box.area > 0 else { throw .unsupported }
            return try drawing(
                { (drawing: inout Picture.Renderer.Metal.Drawing) throws(Picture.Renderer.Error) in
                    let resolved = try drawing.resolved(picture, under: .dark)
                    try drawing.resolve(resolved, under: .dark, in: box)
                    let canvas = try drawing.flooded(box, with: background)
                    let state = Picture.Renderer.CPU.State(transform: .identity, mask: nil, studio: .dark)
                    try drawing.draw(resolved, on: canvas, .init(cpu: state, mask: nil), beneath: [])
                    guard encoded else {
                        let sent = try drawing.commit()
                        drawing.stores.flights[sent.flight]?.reply = .render(canvas)
                        return sent.flight
                    }
                    let pixels = try drawing.encoded(canvas)
                    let sent = try drawing.commit()
                    drawing.stores.flights[sent.flight]?.reply = .encode(canvas, pixels, width: width, height: height)
                    return sent.flight
                },
                done: done
            )
        }

        /// Encodes and sends the commands that draw a picture over a background of `width` by `height` pixels and
        /// write it, each pixel encoded as `Pixel.BGRA(_:)` encodes it, into the top left of a texture
        /// of 8-bit BGRA (`MTLPixelFormat.bgra8Unorm`), and gives their number: the texture holds the picture once
        /// they have finished. A texture of another format, or smaller than the picture, fails with
        /// `.unsupported` before anything is sent.
        mutating func presented(
            _ picture: Picture,
            width: Int,
            height: Int,
            over background: Picture.Pixel,
            into texture: any MTLTexture,
            done: @escaping @Sendable (UInt64, Picture.Renderer.Error.Device?) -> Void
        ) throws(Picture.Renderer.Error) -> UInt64 {
            guard width > 0, height > 0, texture.pixelFormat == .bgra8Unorm, texture.width >= width, texture.height >= height else {
                throw .unsupported
            }
            let box = Picture.Renderer.CPU.Box(left: 0, top: 0, right: width, bottom: height)
            return try drawing(
                { (drawing: inout Picture.Renderer.Metal.Drawing) throws(Picture.Renderer.Error) in
                    let resolved = try drawing.resolved(picture, under: .dark)
                    try drawing.resolve(resolved, under: .dark, in: box)
                    let canvas = try drawing.flooded(box, with: background)
                    let state = Picture.Renderer.CPU.State(transform: .identity, mask: nil, studio: .dark)
                    try drawing.draw(resolved, on: canvas, .init(cpu: state, mask: nil), beneath: [])
                    try drawing.present(canvas, into: texture)
                    drawing.retire(canvas.buffer)
                    return try drawing.commit().flight
                },
                done: done
            )
        }
    }

    extension Picture.Renderer.Metal.Drawing {
        /// A picture drawn over a raster's pixels, its commands encoded and not yet sent.
        mutating func drawn(
            _ picture: Picture,
            over raster: Raster<Picture.Pixel>
        ) throws(Picture.Renderer.Error) -> Picture.Renderer.Metal.Canvas {
            let resolved = try self.resolved(picture, under: .dark)
            let whole = Picture.Renderer.CPU.Canvas(raster)
            try resolve(resolved, under: .dark, in: whole.box)
            let canvas = try self.canvas(whole)
            let state = Picture.Renderer.CPU.State(transform: .identity, mask: nil, studio: .dark)
            try draw(resolved, on: canvas, .init(cpu: state, mask: nil), beneath: [])
            return canvas
        }

        /// A picture with every image the GPU does not draw itself given its pixels, drawn by the renderer in
        /// pure Swift into the context's own kept images.
        mutating func resolved(_ picture: Picture, under studio: Picture.Studio) throws(Picture.Renderer.Error) -> Picture {
            let leaving: (Picture.Image) -> Bool = { Picture.Renderer.Metal.Images.part($0) != nil }
            try Picture.Renderer.CPU.keep(picture, under: studio, in: &stores.cache, leaving: leaving)
            let held = stores.cache
            return try stores.cache.resolved(picture, under: studio, leaving: leaving) { (key: Picture.Renderer.CPU.Cache.Key) throws(Picture.Renderer.Error) in
                try key.source.raster(through: Picture.Renderer.cpu(held, studio: key.studio))
            }
        }
    }
#endif
