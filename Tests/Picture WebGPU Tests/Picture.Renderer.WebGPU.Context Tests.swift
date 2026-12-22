#if WebGPU
    import Picture
    import Picture_CPU
    import Picture_Sample
    import Synchronization
    import Testing

    @testable import Picture_WebGPU

    @Suite
    struct `Picture.Renderer.WebGPU.Context Tests` {

        static let side: Cardinal = 40

        static let pictures: [(name: String, picture: Picture)] =
            Picture.Sample.ported.map { ($0.name, $0.picture) } + Picture.Sample.strokes + Picture.Sample.shown + Picture.Sample.grained.map { ($0.name, $0.picture) }

        struct Missing: Swift.Error {}

        static func context(words: Cardinal = Cardinal(UInt(1) << 24)) throws -> Picture.Renderer.WebGPU.Context {
            guard let context = Picture.Renderer.WebGPU.Context(words: words) else { throw Missing() }
            return context
        }

        static func failure(
            _ context: inout Picture.Renderer.WebGPU.Context,
            _ work: (inout Picture.Renderer.WebGPU.Context) throws(Picture.Renderer.Error) -> Void
        ) -> Picture.Renderer.Error? {
            do throws(Picture.Renderer.Error) {
                try work(&context)
                return nil
            } catch {
                return error
            }
        }

        static let full = Picture.Renderer.Error.device(.init("Shader.WebGPU.Heap.take(_:)", reason: "the heap is full"))

        @Test
        func `Every picture is drawn with shaders that exist, in each way of drawing`() throws {
            for (name, picture) in Self.pictures {
                var context = try Self.context()
                let failure = Self.failure(&context) { context throws(Picture.Renderer.Error) in
                    try context.present(picture, width: Self.side, height: Self.side, over: .transparent)
                    try context.render(picture, width: Self.side, height: Self.side, over: Picture.Sample.cream.pixel) { _ in }
                    try context.encode(picture, width: Self.side, height: Self.side, over: Picture.Sample.cream.pixel) { _ in }
                }
                #expect(failure == nil, "\(name)")
                let kernels = context.kernels
                #expect(!kernels.isEmpty, "\(name)")
            }
        }

        @Test
        func `Drawing the same pictures again takes no more of the heap`() throws {
            var context = try Self.context()
            func round() throws -> Int {
                for (_, picture) in Self.pictures { try context.draw(picture, width: Self.side, height: Self.side, over: .transparent) }
                return context.words
            }
            _ = try round()
            let second = try round()
            #expect(try round() == second)
        }

        @Test
        func `A heap without room is no context, or fails as a device does`() throws {
            #expect(throws: Missing.self) { _ = try Self.context(words: 16) }
            var small = try Self.context(words: 1024)
            let drawing = Self.failure(&small) { context throws(Picture.Renderer.Error) in
                try context.draw(Picture.Sample.content, width: 400, height: 400, over: .transparent)
            }
            #expect(drawing == Self.full)
            let writing = Self.failure(&small) { context throws(Picture.Renderer.Error) in _ = try context.take([UInt32](repeating: 0, count: 4096)) }
            #expect(writing == Self.full)
        }

        @Test
        func `A raster of no pixels or too many is refused, and nothing is shown before something is drawn`() throws {
            var context = try Self.context()
            let early = context.show()
            #expect(!early)
            for (width, height): (Cardinal, Cardinal) in [(0, 4), (70_000, 70_000)] {
                let failure = Self.failure(&context) { context throws(Picture.Renderer.Error) in try context.draw(.empty, width: width, height: height, over: .transparent) }
                #expect(failure == .unsupported)
            }
            try context.draw(.empty, width: 4, height: 4, over: .transparent)
            let shown = context.show()
            #expect(shown)
        }

        @Test
        func `Pixels carried are read back once, and coverage is compared where a picture has shapes`() throws {
            var context = try Self.context()
            let landed = Atomic(0)
            let pixels = [Picture.Pixel](repeating: Picture.Color.white.pixel, count: 16)
            try context.carried(pixels, width: 4, height: 4, by: SIMD2(0.5, 0)) { _ in _ = landed.add(1, ordering: .relaxed) }
            #expect(landed.load(ordering: .relaxed) == 1)
            let short = Self.failure(&context) { context throws(Picture.Renderer.Error) in try context.carried(pixels, width: 4, height: 5, by: .zero) { _ in } }
            #expect(short == .unsupported)
            for (_, picture) in Self.pictures {
                do throws(Picture.Renderer.Error) {
                    try context.covering(picture, width: 40, height: 40) { _ in }
                } catch {
                    #expect(error == .unsupported)
                }
            }
        }

        @Test
        func `A blur too small to see in one direction copies its sheet to the box of the next step`() throws {
            func kernels(_ effects: [Picture.Effect], across: Double, down: Double) throws -> [Swift.String] {
                let layer = Picture.Element.layer(Picture.Layer(Picture.Sample.content, effects: effects))
                let picture = Picture([.group(.init([layer], transform: Picture.Transform(rows: [[across, 0, 0], [0, down, 0]])))])
                var context = try Self.context()
                try context.draw(picture, width: 20, height: 20, over: .transparent)
                return context.kernels
            }
            let blur = Picture.Effect.blur(.init(deviation: 0.2))
            #expect(try kernels([blur], across: 5, down: 1).contains("copy"))
            #expect(try kernels([blur, .threshold(.init(level: 0.3, knee: 0.2))], across: 1, down: 1).contains("copy"))
            #expect(try !kernels([blur], across: 5, down: 5).contains("copy"))
        }
    }
#endif
