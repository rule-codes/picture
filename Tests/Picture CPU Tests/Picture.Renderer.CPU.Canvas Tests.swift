#if CPU
    import Color
    import Mesh
    import Numeric
    import Picture
    import Polygon
    import Projection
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
            for command in [Picture.Renderer.Plan.Command.open(0), .clip(3), .composite(1), .shape(shape, on: 0, state: 9), .layer(.init([]), on: 0, state: 0)] {
                var plan = try Picture.Renderer.Plan([], transform: .identity, studio: .dark, over: box)
                plan.commands = [command]
                var canvas = CPU.Canvas(box, repeating: Self.white)
                #expect(throws: Picture.Renderer.Error.unsupported) { try canvas.run(plan) }
                #expect(canvas.pixels == [Picture.Pixel](repeating: Self.white, count: 4))
            }
        }

        static let still = CPU.State(transform: .identity, mask: nil)
        static let flat = CPU.State(transform: Picture.Transform(rows: [[1, 0, 0], [0, 0, 0]]), mask: nil)
        static let square = Tests.rectangle(10, 10, 20, 20)

        static func field(_ color: Picture.Color = .white) -> CPU.Canvas {
            CPU.Canvas(Box(left: 0, top: 0, right: 40, bottom: 40), repeating: color.pixel)
        }

        @Test
        func `A stroke reaches half its width, further at a square end and at a mitred corner, and without a bound when it has none`() {
            func bounds(_ width: Double, _ join: Picture.Plane.Path.Stroke.Join, _ cap: Picture.Plane.Path.Stroke.Cap) -> Box? {
                let stroke = Picture.Shape.Stroke(.solid(.black), pen: .init(width: .init(_unchecked: width), join: join, cap: cap))
                return CPU.Canvas.bounds(of: .shape(.init(Self.square, stroke: stroke)), .identity)
            }
            #expect(bounds(4, .round, .round) == Box(left: 7, top: 7, right: 33, bottom: 33))
            #expect(bounds(4, .round, .square) == Box(left: 6, top: 6, right: 34, bottom: 34))
            #expect(bounds(4, .miter(limit: 3), .round) == Box(left: 3, top: 3, right: 37, bottom: 37))
            #expect(bounds(.infinity, .round, .round) == nil)
        }

        @Test
        func `The bounds of what draws nothing are empty, and those of what may draw anywhere are unknown but for a clip`() throws {
            let scene = Picture.Element.scene(try Self.scene([]))
            let blurred = Picture.Element.layer(.init([Tests.fill(Self.square, .black)], effects: [.blur(.init(deviation: 2))]))
            let skewed = Picture.Transform(rows: [[1, 1, 0], [0, 1, 0]])

            #expect(CPU.Canvas.bounds(of: .shape(.init(Picture.Plane.Path(subpaths: []), fill: .init(.solid(.black)))), .identity) == .empty)
            #expect(CPU.Canvas.bounds(of: scene, .identity) == nil)
            #expect(CPU.Canvas.bounds(of: .group(.init([scene], clip: .init(Self.square))), .identity) == Box(left: 9, top: 9, right: 31, bottom: 31))
            #expect(CPU.Canvas.bounds(of: .group(.init([Tests.fill(Tests.rectangle(0, 0, 15, 40), .black)], clip: .init(Self.square))), .identity) == Box(left: 9, top: 9, right: 16, bottom: 31))
            #expect(CPU.Canvas.bounds(of: blurred, Self.flat.transform) == .empty)
            #expect(CPU.Canvas.bounds(of: blurred, skewed) == nil)
        }

        @Test
        func `The bounds of sprites, panes, groups and layers hold what each draws`() throws {
            let sprites = Picture.Sprites(
                [.init(center: Tests.at(20, 20), radius: 5, color: Tests.red), .init(center: Tests.at(100, 100), radius: 0, color: Tests.red)],
                profile: .hard
            )
            let filled = Tests.fill(Self.square, .black)
            let region = Picture.Plane.Region.rectangle(.init(llx: 10, lly: 10, urx: 30, ury: 30), radius: 4)
            let inside = Box(left: 10, top: 10, right: 30, bottom: 30)
            let pane = try #require(CPU.Canvas.bounds(of: .pane(Picture.Glass.Pane(region, glass: .init())), .identity))

            #expect(CPU.Canvas.bounds(of: .sprites(sprites), .identity) == Box(left: 14, top: 14, right: 26, bottom: 26))
            #expect(pane.intersection(inside) == inside)
            #expect(CPU.Canvas.bounds(of: .group(.init([filled], transform: .translation(Vector([5, 0])))), .identity) == Box(left: 14, top: 9, right: 36, bottom: 31))
            #expect(CPU.Canvas.bounds(of: .layer(.init([filled])), .identity) == Box(left: 9, top: 9, right: 31, bottom: 31))
        }

        @Test
        func `A read of no raster, or at no place, is transparent`() {
            #expect(CPU.Canvas.sample(.empty, .empty, 1, 1, edge: .extend) == .transparent)
            #expect(CPU.Canvas.sample(Self.field().raster, Self.field().box, .nan, 1, edge: .extend) == .transparent)
            #expect(CPU.Canvas.sample(Self.field().raster, Self.field().box, 50, 50, edge: .extend) == Self.white)
        }

        @Test
        func `A drawing under a mask changes no more than the mask's share`() throws {
            var canvas = Self.field()
            let mask = CPU.Mask(box: Box(left: 10, top: 10, right: 12, bottom: 11), values: [1, 0.5])
            try canvas.draw([Tests.fill(Self.square, .black)], CPU.State(transform: .identity, mask: mask))

            #expect(canvas[10, 10] == Picture.Color.black.pixel)
            #expect(canvas[11, 10] == Self.white.interpolated(to: Picture.Color.black.pixel, at: 0.5))
            #expect(canvas[12, 10] == Self.white && canvas[10, 11] == Self.white)
        }

        @Test
        func `What a transform presses flat, or stands outside the canvas, draws nothing`() throws {
            let region = Picture.Plane.Region.rectangle(.init(llx: 10, lly: 10, urx: 30, ury: 30), radius: 4)
            let pane = Picture.Glass.Pane(region, glass: .init(.skin(bend: 0), tint: .black))
            let sprites = Picture.Sprites([.init(center: Tests.at(20, 20), radius: 5, color: Tests.red)], profile: .hard)
            var canvas = Self.field()
            try canvas.draw(pane, Self.flat)
            canvas.draw(sprites, Self.flat)
            try canvas.draw(pane, CPU.State(transform: .translation(Vector([500, 0])), mask: nil))
            #expect(canvas.pixels == Self.field().pixels)

            canvas = CPU.Canvas(canvas.box, repeating: .transparent)
            canvas.draw(sprites, Self.still)
            #expect(canvas[20, 20] == Tests.red.pixel)
            #expect(canvas[26, 20] == .transparent)
        }

        @Test
        func `A pane of a skin shows its tint over the picture, and a hard shadow ends at its edge`() throws {
            let region = Picture.Plane.Region.rectangle(.init(llx: 10, lly: 10, urx: 30, ury: 30), radius: 2)
            let tint = Picture.Color(red: 1, green: 0, blue: 0, alpha: 0.5)
            let shadow = Picture.Glass.Shadow(color: .black, softness: 0, offset: Vector([6, 0]))
            var canvas = Self.field()
            try canvas.draw(Picture.Glass.Pane(region, glass: .init(.skin(bend: 0), tint: tint), thickness: 4, boundary: 2, shadows: [shadow]), Self.still)

            #expect(Tests.close(canvas[20, 20], tint.pixel.composited(over: Self.white)))
            #expect(Tests.close(canvas[33, 20], Picture.Color.black.pixel))
            #expect(canvas[38, 20] == Self.white && canvas[8, 20] == Self.white)
        }

        static func scene(
            _ models: [Picture.Scene.Model],
            shadows: [Picture.Glass.Shadow] = [],
            haze: Picture.Scene.Haze? = nil
        ) throws -> Picture.Scene {
            let projection = try Projection<Double>.orthographic(width: 4, height: 4, near: 0, far: 10, depth: .unit)
            return Picture.Scene(camera: .init(projection: projection), viewport: .init(llx: 0, lly: 0, urx: 40, ury: 40), models: models, haze: haze, shadows: shadows)
        }

        static func plate(_ x: Double, _ y: Double, side: Double, depth z: Double = -5, sides: [Polygon<Tagged<Point<3, Double>, Ordinal>>] = [Polygon(0, 1, 2, 3)]) throws -> Mesh<Point<3, Double>> {
            let h = side / 2
            return try Mesh(vertices: [.init([x - h, y - h, z]), .init([x + h, y - h, z]), .init([x + h, y + h, z]), .init([x - h, y + h, z])], faces: sides)
        }

        @Test
        func `Under half a mask a pane's shadow darkens deep beneath the pane as it does at its rim`() throws {
            let region = Picture.Plane.Region.rectangle(.init(llx: 0, lly: 0, urx: 80, ury: 80), radius: 2)
            let shadow = Picture.Glass.Shadow(color: Picture.Color(red: 0, green: 0, blue: 0, alpha: 0.5), softness: 0, offset: Vector([0, 0]))
            let box = Box(left: 0, top: 0, right: 80, bottom: 80)
            var canvas = CPU.Canvas(box, repeating: Self.white)
            let half = CPU.State(transform: .identity, mask: CPU.Mask(box: box, values: [Float](repeating: 0.5, count: box.area)))
            try canvas.draw(Picture.Glass.Pane(region, glass: .init(.skin(bend: 0)), thickness: 4, boundary: 2, shadows: [shadow]), half)

            #expect(Tests.close(canvas[40, 40], Tests.pixel(0.875, 0.875, 0.875, 1)))
            #expect(Tests.close(canvas[40, 40], canvas[6, 40]))
        }

        @Test
        func `A pane stretched one way and pressed the other is drawn whole, and nothing a pixel and a half away`() throws {
            let glass = Picture.Glass(.skin(bend: 0), tint: Tests.red)
            let region = Picture.Plane.Region.rectangle(.init(llx: 0, lly: 5.5, urx: 10, ury: 300), radius: 0)
            var canvas = Self.field()
            let state = CPU.State(transform: Picture.Transform(rows: [[8, 0, 0], [0, 0.125, 0]]), mask: nil)
            try canvas.draw(Picture.Glass.Pane(region, glass: glass, thickness: 4, boundary: 2), state)

            #expect((0..<40).allSatisfy { canvas[$0, 0] == Self.white })
            for y in 2..<37 { #expect(Tests.close(canvas[20, y], Tests.red.pixel), "row \(y)") }
        }

        @Test
        func `A pixel whose samples are all smooth takes one, at its middle, and one with a gap takes each`() {
            func taken(leaving gap: (row: Int, column: Int)?) -> [[Int]] {
                var canvas = CPU.Canvas(Box(left: 0, top: 0, right: 1, bottom: 1), repeating: .transparent)
                var read: [[Int]] = []
                unsafe canvas.tiles([canvas.box]) { pixels, box, tile in
                    unsafe CPU.Canvas.visit(
                        pixels,
                        box,
                        tile,
                        smooth: { _, _ in true },
                        taken: { row, column -> Bool? in row == gap?.row && column == gap?.column ? nil : true },
                        value: { _, _, _, row, column, _, _ in
                            read.append([row, column])
                            return Self.white
                        },
                        finish: { _, _, _, mean in mean }
                    )
                }
                return read
            }
            #expect(taken(leaving: nil) == [[2, 2]])
            #expect(taken(leaving: (1, 2)).count == 15)
        }

        @Test
        func `Normals are alike up to a stated turn`() {
            let across = Vector<3, Double>([1, 0, 0])
            #expect(CPU.Canvas.alike(across, Vector([0.9995, 0, 0.031])))
            #expect(!CPU.Canvas.alike(across, Vector([0.9994, 0, 0.034])))
        }

        @Test
        func `A face exactly at the far plane is drawn, flat or glass`() throws {
            let glass = Picture.Glass(.skin(bend: 0), tint: Picture.Color(red: 1, green: 0, blue: 0, alpha: 0.5))
            for (material, expected) in [
                (Picture.Scene.Material.flat(Tests.red), Tests.red.pixel), (.glass(glass), Picture.Glass.Shading(glass).pixel(over: Self.white)),
            ] {
                var canvas = Self.field()
                try canvas.draw(Self.scene([.init(Self.plate(0, 0, side: 2, depth: -10), material: material)]), Self.still)
                #expect(Tests.close(canvas[20, 20], expected))
            }
        }

        static func lines() throws -> CPU.Canvas {
            let box = Self.field().box
            return try CPU.Canvas(box: box, pixels: (0..<box.area).map { $0.isMultiple(of: 2) ? Self.white : Picture.Color.black.pixel })
        }

        @Test
        func `A level plate of clear glass shows lines of one pixel sharp`() throws {
            var canvas = try Self.lines()
            try canvas.draw(Self.scene([.init(Self.plate(0, 0, side: 2), material: .glass(.init(.skin(bend: 0))))]), Self.still)
            #expect(Tests.close(canvas[20, 20], Self.white) && Tests.close(canvas[21, 20], Picture.Color.black.pixel))
        }

        @Test
        func `Glass half hidden behind a face within one pixel shows on the other half alone`() throws {
            let glass = Picture.Glass(.skin(bend: 0), tint: .black)
            let cover = Picture.Scene.Model(try Self.plate(-0.95, 0, side: 2, depth: -2), material: .flat(Tests.red))
            var canvas = Self.field()
            try canvas.draw(Self.scene([.init(Self.plate(0, 0, side: 2), material: .glass(glass)), cover]), Self.still)

            #expect(canvas[19, 20] == Tests.red.pixel)
            #expect(Tests.close(canvas[21, 20], Picture.Color.black.pixel))
            let edge = canvas[20, 20]
            #expect(edge.color.red > 0.3 && edge.color.red < 0.7)
        }

        @Test
        func `Haze without density leaves a surface its colour`() throws {
            var canvas = Self.field()
            try canvas.draw(Self.scene([.init(Self.plate(0, 0, side: 2), material: .flat(Tests.red))], haze: .init(.black, density: 0)), Self.still)
            #expect(canvas[20, 20] == Tests.red.pixel)
        }

        @Test
        func `A surface at the far end of an endless view is the haze's colour`() throws {
            let projection = try Projection<Double>(.perspective, left: -1, right: 1, bottom: -1, top: 1, near: 1, far: 1e300, depth: .unit)
            let camera = Picture.Scene.Camera(projection: projection)
            #expect(camera.distance(at: 1) == nil)
            let plate = Picture.Scene.Model(try Self.plate(0, 0, side: 4e20, depth: -1e20), material: .flat(Tests.red))
            let scene = Picture.Scene(camera: camera, viewport: .init(llx: 0, lly: 0, urx: 40, ury: 40), models: [plate], haze: .init(.black, density: 1))
            var canvas = Self.field()
            try canvas.draw(scene, Self.still)
            #expect(canvas[20, 20] == Picture.Color.black.pixel)
        }

        @Test
        func `Two far plates of glass throw their own hard shadows, and between them the picture stays`() throws {
            let glass = Picture.Scene.Material.glass(.init(.skin(bend: 0), tint: Picture.Color(red: 1, green: 0, blue: 0, alpha: 0.5)))
            let shadow = Picture.Glass.Shadow(color: .black, softness: 0, offset: Vector([4, 0]))
            let picture = Picture.Element.scene(
                try Self.scene([.init(Self.plate(-1.6, 1.6, side: 0.4), material: glass), .init(Self.plate(1.4, -1.6, side: 0.4), material: glass)], shadows: [shadow])
            )
            var canvas = CPU.Canvas(Box(left: 0, top: 0, right: 120, bottom: 120), repeating: Self.white)
            try canvas.draw([.group(.init([picture], transform: .init(rows: [[3, 0, 0], [0, 3, 0]])))], Self.still)

            #expect(Tests.close(canvas[12, 12], Picture.Color(red: 1, green: 0, blue: 0, alpha: 0.5).pixel.composited(over: Self.white)))
            #expect(canvas[27, 12].color.red < 0.1 && canvas[117, 108].color.red < 0.1)
            #expect(canvas[60, 60] == Self.white && canvas[40, 12] == Self.white)
        }

        @Test
        func `Glass whose two sides face away from each other at every corner shows the picture under its tint`() throws {
            let glass = Picture.Glass(.skin(bend: 9), tint: Picture.Color(red: 1, green: 0, blue: 0, alpha: 0.5))
            var canvas = Self.field()
            try canvas.draw(Self.scene([.init(Self.plate(0, 0, side: 2, sides: [Polygon(0, 1, 2, 3), Polygon(3, 2, 1, 0)]), material: .glass(glass))]), Self.still)

            #expect(Tests.close(canvas[20, 20], Picture.Glass.Shading(glass).pixel(over: Self.white)))
            #expect(canvas[5, 5] == Self.white)
        }

        @Test
        func `A scene's glass whose frost is no number shows nothing but its tint`() throws {
            let glass = Picture.Glass(.skin(bend: 0), tint: Picture.Color(red: 1, green: 0, blue: 0, alpha: 0.5), frost: .nan)
            var canvas = Self.field()
            try canvas.draw(Self.scene([.init(Self.plate(0, 0, side: 2), material: .glass(glass))]), Self.still)

            #expect(Tests.close(canvas[20, 20], Picture.Glass.Shading(glass).pixel(over: .transparent).composited(over: .transparent)))
        }

        @Test
        func `A layer that was never opened, or whose step is pressed flat, leaves the sheet beneath as it is`() throws {
            let layer = Picture.Layer([Tests.fill(Self.square, .black)], effects: [.blur(.init(deviation: 2))])
            let whole = try Picture.Renderer.Plan([.layer(layer)], transform: .identity, studio: .dark, over: Self.field().box)
            var canvas = Self.field()
            try canvas.run(whole)
            #expect(canvas[20, 20].color.red < 0.1)

            var unopened = whole
            unopened.commands.removeAll { if case .open = $0 { true } else { false } }
            canvas = Self.field()
            try canvas.run(unopened)
            #expect(canvas.pixels == Self.field().pixels)

            var pressed = whole
            pressed.commands = whole.commands.map { command in
                guard case .step(var step) = command else { return command }
                step.transform = Self.flat.transform
                return .step(step)
            }
            canvas = Self.field()
            try canvas.run(pressed)
            #expect(canvas.pixels == Self.field().pixels)
        }
    }
#endif
