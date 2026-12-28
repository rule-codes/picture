#if CPU
    import Color
    import Picture
    import Testing

    @testable import Picture_CPU

    @Suite
    struct `Picture.Renderer.CPU.Canvas Tests` {
        typealias Tests = `Picture CPU Tests`
        typealias CPU = Picture.Renderer.CPU
        typealias Box = Picture.Renderer.CPU.Box

        static let white = Picture.Color.white.pixel

        @Test(arguments: [0, 5, 7])
        func `Too few or too many pixels are refused`(count: Int) {
            let box = Box(left: -1, top: 4, right: 1, bottom: 7)
            #expect(throws: Picture.Renderer.Error.unsupported) {
                try CPU.Canvas(box: box, pixels: [Picture.Pixel](repeating: Self.white, count: count))
            }
        }

        @Test
        func `As many pixels as the box has are the raster it gives, row by row`() throws {
            let box = Box(left: -1, top: 4, right: 1, bottom: 7)
            let pixels = (0..<6).map { Picture.Color(gray: Float($0) / 8).pixel }
            let canvas = try CPU.Canvas(box: box, pixels: pixels)

            #expect(canvas.raster.pixels == pixels)
            #expect(Int(clamping: canvas.raster.width) == 2 && Int(clamping: canvas.raster.height) == 3)
            #expect(canvas[0, 5] == pixels[3])
            #expect(canvas[1, 5] == .transparent && canvas[0, 7] == .transparent && canvas[-2, 4] == .transparent)
        }

        @Test
        func `A copy takes the pixels both boxes hold and leaves the rest`() {
            var canvas = CPU.Canvas(Box(left: 0, top: 0, right: 3, bottom: 2), repeating: .transparent)
            canvas.copy(CPU.Canvas(Box(left: 2, top: 1, right: 9, bottom: 9), repeating: Self.white))
            canvas.copy(CPU.Canvas(.empty, repeating: Self.white))

            #expect(canvas.pixels == [.transparent, .transparent, .transparent, .transparent, .transparent, Self.white])
        }

        @Test
        func `Drawing on a canvas without pixels leaves it without pixels`() throws {
            var canvas = CPU.Canvas(.empty, repeating: .transparent)
            try canvas.draw([Tests.fill(Tests.rectangle(0, 0, 4, 4), .white)], CPU.State(transform: .identity, mask: nil))
            canvas.update(Box(left: 0, top: 0, right: 4, bottom: 4)) { _, _, _ in Self.white }
            unsafe canvas.rows(Box(left: 0, top: 0, right: 4, bottom: 4)) { _, _, _, _ in Issue.record("a row was visited") }
            unsafe canvas.tiles([1]) { _, _, _ in Issue.record("a tile was visited") }

            #expect(canvas.pixels.isEmpty)
        }

        @Test
        func `A plan that names what it does not hold is refused`() throws {
            let box = Box(left: 0, top: 0, right: 2, bottom: 2)
            let shape = Picture.Shape(Tests.rectangle(0, 0, 2, 2), fill: .init(.solid(.white)))
            for command in [Picture.Renderer.Plan.Command.open(0), .clip(3), .composite(1), .shape(shape, on: 0, state: 9)] {
                var plan = try Picture.Renderer.Plan([], transform: .identity, studio: .dark, over: box)
                plan.commands = [command]
                var canvas = CPU.Canvas(box, repeating: Self.white)
                #expect(throws: Picture.Renderer.Error.unsupported) { try canvas.run(plan) }
                #expect(canvas.pixels == [Picture.Pixel](repeating: Self.white, count: 4))
            }
        }
    }
#endif
