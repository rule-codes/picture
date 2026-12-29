import Testing

extension `Picture CPU Tests` {
    @Suite
    struct `A step of an effect holds at its limits` {}
}

#if CPU
    import Picture

    @testable import Picture_CPU

    extension `Picture CPU Tests`.`A step of an effect holds at its limits` {
        typealias Tests = `Picture CPU Tests`
        typealias CPU = Picture.Renderer.CPU

        static let box = CPU.Box(left: 2, top: 3, right: 9, bottom: 7)

        static func step(_ effect: Picture.Effect) throws -> CPU.Step? {
            try CPU.Step.steps(effect, .identity, .identity).first
        }

        @Test
        func `A zoom too small to change a scale has no step`() throws {
            #expect(try CPU.Step.steps(.zoom(.init(center: Tests.at(0, 0), amount: 1e-17)), .identity, .identity).isEmpty)
            #expect(try CPU.Step.steps(.zoom(.init(center: Tests.at(0, 0), amount: 0.25)), .identity, .identity).count == 2)
        }

        @Test
        func `A zoom that ends without bound reads its middle once`() throws {
            let sheet = CPU.Canvas(Self.box) { x, _ in Picture.Color(gray: Float(x) / 16).pixel }
            let zoom = CPU.Step.zoom { x, y, share in (share == 1 ? .infinity : x, y) }
            #expect(try zoom.applied(to: sheet, over: Self.box).pixels == sheet.pixels)
        }

        @Test
        func `A blur without an end is refused, on either side of the width from which boxes spread it`() {
            #expect(throws: Picture.Renderer.Error.unsupported) { try Self.step(.blur(.init(deviation: .infinity))) }
            for deviation in [-1, -Double.infinity, .nan, .infinity] { #expect(CPU.Spread(deviation: deviation) == nil) }
        }

        @Test
        func `A field that moves a pixel without bound reads nothing, a swirl without bound the pixels it asks for`() throws {
            let field = try #require(try Self.step(.displacement(.init(seed: .init(1, 2), frequency: 0.1, amplitude: .infinity))))
            #expect(field.reads(Self.box) == .empty)
            #expect(field.support(Self.box) == nil)
            let swirl = try #require(try Self.step(.swirl(.init(center: Tests.at(5, 5), radius: 1e308, angle: .init(1e-300)))))
            #expect(swirl.support(Self.box) == nil)
            #expect(swirl.reads(Self.box) == CPU.Box(left: 2, top: 3, right: 10, bottom: 8))
        }

        @Test
        func `A field with a bound reaches a pixel past it, a tone and a blur as far as they read`() throws {
            let field = try #require(try Self.step(.displacement(.init(seed: .init(1, 2), frequency: 0.1, amplitude: 1.25))))
            #expect(field.support(Self.box) == Self.box.expanded(4, 4) && field.reads(Self.box) == Self.box.expanded(4, 4))
            #expect(field.support(nil) == nil)
            let blur = try #require(try Self.step(.blur(.init(deviation: 1))))
            #expect(blur.support(Self.box) == blur.reads(Self.box))
            #expect(try Self.step(.threshold(.init()))?.support(Self.box) == Self.box)
        }

        @Test
        func `A blur under a transform that flattens it is a blur of nothing`() throws {
            let flat = Picture.Transform(rows: [[0, 0, 0], [0, 0, 0]])
            guard case .blur(let across, let down)? = try CPU.Step.steps(.blur(.init(deviation: 3)), flat, .identity).first else {
                Issue.record("a blur is no blur")
                return
            }
            #expect(across.still && down.still)
        }

        @Test
        func `A kaleidoscope is toned where it has spokes or a seam`() throws {
            let plain = Picture.Effect.Kaleidoscope(center: Tests.at(5, 5), segments: 6)
            var spoked = plain
            spoked.spokes = Tests.red
            var seamed = plain
            seamed.seam = .init(Tests.red, width: 1)
            var both = spoked
            both.seam = seamed.seam
            #expect(try [plain, spoked, seamed, both].map { try CPU.Step.steps(.kaleidoscope($0), .identity, .identity).count } == [1, 2, 2, 2])
        }

        @Test
        func `An empty box reads nothing and is drawn empty`() throws {
            let blur = try #require(try Self.step(.blur(.init(deviation: 1))))
            #expect(blur.reads(.empty) == .empty)
            #expect(blur.reads(Self.box) != Self.box)
            let sheet = CPU.Canvas(Self.box, repeating: Picture.Color.white.pixel)
            #expect(try blur.applied(to: sheet, over: .empty).pixels.isEmpty)
        }

        @Test
        func `A tone changes the pixels of its box, a step that is no tone none`() throws {
            let threshold = try #require(try Self.step(.threshold(.init(level: 0.5, knee: 0.5))))
            let sheet = CPU.Canvas(Self.box, repeating: Picture.Color(gray: 0.75).pixel)
            var toned = sheet
            threshold.toned(&toned)
            #expect(toned.pixels != sheet.pixels && toned.pixels != CPU.Canvas(Self.box, repeating: .transparent).pixels)
            #expect(threshold.tones && threshold.reads(Self.box) == Self.box)
            #expect(try threshold.applied(to: sheet, over: Self.box).pixels == toned.pixels)
            var empty = CPU.Canvas(.empty, repeating: .transparent)
            threshold.toned(&empty)
            #expect(empty.pixels.isEmpty)
            let blur = try #require(try Self.step(.blur(.init(deviation: 1))))
            var kept = sheet
            blur.toned(&kept)
            #expect(kept.pixels == sheet.pixels && !blur.tones)
        }

        @Test
        func `Taps leave out a weight too faint to be seen, and a spread of nothing has none`() throws {
            let kernel = try Raster<Picture.Pixel>.Kernel<Float>(weights: [0x1p-14, 0.25, 1, 0.25, 0x1p-14])
            let taps = try #require(CPU.Spread.exact(kernel).taps)
            #expect(taps.offsets == [-1, 0, 1])
            #expect(taps.parameters == [1, 0.8, Float(1.0 / 6)])
            #expect(CPU.Spread.boxes(.identity).taps == nil)
            #expect(CPU.Spread.boxes(.identity).still)
        }
    }
#endif
