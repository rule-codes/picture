#if Metal && canImport(Metal)
    public import Metal
    public import Picture
    public import Shader
    public import Shader_Metal
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal {
        public struct Context: ~Copyable {
            let setup: Setup
            let empty: any MTLBuffer
            var stores: Stores

            public init?(keeping pixels: Cardinal? = nil, timing: Shader.Metal.Timing? = nil, among owners: Cardinal = 1) {
                guard let gpu = Device.shared, let empty = gpu.device.makeBuffer(length: 16, options: .storageModeShared) else { return nil }
                var lanes: [any MTLCommandQueue] = []
                for _ in 0..<Images.lanes {
                    guard let queue = gpu.device.makeCommandQueue() else { return nil }
                    lanes.append(queue)
                }
                self.setup = Setup(gpu: gpu, lanes: lanes, timing: timing)
                self.empty = empty
                self.stores = Stores(keeping: pixels.map { Int(clamping: $0) } ?? Picture.Renderer.CPU.keeping, among: Int(clamping: owners))
            }
        }
    }

    extension Picture.Renderer.Metal.Context {
        public var device: any MTLDevice { setup.gpu.device }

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

        mutating func left() -> [Picture.Renderer.Metal.Fallback] {
            let left = stores.left
            stores.left = []
            return left
        }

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
        mutating func drawn(
            _ picture: Picture,
            over raster: Raster<Picture.Pixel>
        ) throws(Picture.Renderer.Error) -> Picture.Renderer.Metal.Canvas {
            let resolved = try self.resolved(picture, under: .dark)
            let whole = try Picture.Renderer.CPU.Canvas(raster)
            try resolve(resolved, under: .dark, in: whole.box)
            let canvas = try self.canvas(whole)
            let state = Picture.Renderer.CPU.State(transform: .identity, mask: nil, studio: .dark)
            try draw(resolved, on: canvas, .init(cpu: state, mask: nil), beneath: [])
            return canvas
        }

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
