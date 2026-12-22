import Testing

extension `Picture CPU Tests` {
    @Suite
    struct `What the renderer in pure Swift hands a graphics card says what it draws itself` {}
}

#if CPU
    import Color
    import Numeric
    import Picture

    @testable import Picture_CPU

    extension `Picture CPU Tests`.`What the renderer in pure Swift hands a graphics card says what it draws itself` {
        typealias Tests = `Picture CPU Tests`
        typealias CPU = Picture.Renderer.CPU
        typealias Box = Picture.Renderer.CPU.Box

        static let box = Box(left: 0, top: 0, right: 40, bottom: 40)
        static let state = CPU.State(transform: .identity, mask: nil)

        @Test
        func `A kernel read tap by tap, each mixed into the ones before, spreads as the renderer spreads`() throws {
            for deviation in [0.0, 0.6, 1.5, 3, 7] {
                let spread = try #require(CPU.Spread(deviation: deviation))
                let taps = try #require(spread.taps)
                #expect(spread.still == (deviation == 0))
                var line = Tests.canvas(81, 1)
                line[x: 40, y: 0] = Picture.Color.white.pixel
                let blurred = spread.spread(line, down: false)
                for x in 0..<81 {
                    var mixed: Float = 0
                    for (offset, parameter) in zip(taps.offsets, taps.parameters) {
                        let read: Float = x + Int(offset) == 40 ? 1 : 0
                        mixed += (read - mixed) * parameter
                    }
                    #expect(abs(mixed - Tests.at(blurred, UInt(x), 0).alpha) < 2e-3, "deviation \(deviation), \(x)")
                }
            }
            #expect(CPU.Spread.chained([(3, 0), (4, 0), (5, 0)]) == ([4], [1]))
        }

        @Test
        func `A wide blur is drawn on fewer pixels, over a grid that holds the box and its reach; a narrow one is not`() throws {
            #expect([1, 7.9, 8, 15, 16, 40].map(Picture.Renderer.Reduction.factor) == [1, 1, 2, 2, 4, 8])
            let box = Box(left: -13, top: 5, right: 90, bottom: 60)
            #expect(try Picture.Renderer.Reduction(.init(deviation: 3), under: .identity, over: box) == nil)
            let wide = Picture.Transform(rows: [[2, 0, 0], [0, 0.5, 0]])
            let reduction = try #require(try Picture.Renderer.Reduction(.init(deviation: 9), under: wide, over: box))
            #expect(reduction.factors == (4, 1))
            #expect(reduction.left.isMultiple(of: 4) && reduction.left <= box.left - reduction.across.reach * 4)
            #expect(reduction.left + reduction.columns * 4 >= box.right + reduction.across.reach * 4)
            #expect(reduction.top <= box.top - reduction.down.reach && reduction.top + reduction.rows >= box.bottom + reduction.down.reach)
        }

        @Test
        func `The lattice holds every cell the box reads, and none when the box is empty or reads too many`() {
            let back = (across: SIMD4<Float>(1, 0, 0, 0), down: SIMD4<Float>(0, 1, 0, 0))
            let lattice = Picture.Renderer.Lattice(Self.box, back: back, frequency: 0.25, phase: 1.5)
            let first = SIMD3(Int32(bitPattern: lattice.origin.x), Int32(bitPattern: lattice.origin.y), Int32(bitPattern: lattice.origin.z))
            #expect(first.x <= 0 && first.y <= 0 && first.z <= 1)
            #expect(first.x + lattice.size.x > 11 && first.y + lattice.size.y > 11 && first.z + lattice.size.z > 3)
            #expect(lattice.count == Int(lattice.size.x) * Int(lattice.size.y) * Int(lattice.size.z))
            #expect(Picture.Renderer.Lattice(.empty, back: back, frequency: 0.25, phase: 0).count == 0)
            #expect(Picture.Renderer.Lattice(Self.box, back: back, frequency: 1000, phase: 0).count == 0)
            #expect(Picture.Renderer.Lattice(Self.box, back: back, frequency: .infinity, phase: 0).count == 0)
        }

        @Test
        func `An image is drawn as part of the picture only when its pixels are bounded and it is read as laid out`() throws {
            typealias Parts = Picture.Renderer.Parts
            let content: Picture = [Tests.fill(Tests.rectangle(0, 0, 4, 4), Tests.red)]
            let frame = Picture.Plane.Rectangle(llx: 0, lly: 0, urx: 4, ury: 3)
            let image = Picture.Image(content, in: frame, scale: 2.5, samples: 3)
            let part = try #require(Parts.part(image)?.part)
            #expect(part.picture == content)
            #expect(Parts.fine(part) == 3 && Parts.fine(.init(content, in: frame, scale: 1, samples: 0)) == 1)
            #expect(try #require(Parts.size(part)) == (10, 8))
            for (scale, samples): (Double, Cardinal) in [(0, 1), (.infinity, 1), (10_000, 1), (1, 65), (2000, 2)] {
                #expect(Parts.size(.init(content, in: frame, scale: scale, samples: samples)) == nil, "scale \(scale), \(samples) samples")
            }
            #expect(Parts.part(Picture.Image(content, in: frame, scale: 1, sampling: .nearest)) == nil)
            #expect(Parts.part(Picture.Image(Tests.canvas(2, 2), placement: Picture.Transform.identity)) == nil)

            let back = try #require(Parts.back(image, .identity))
            let read = back.applied(to: Vector([2, 1]))
            #expect(abs(read[0] - 5) < 1e-9 && abs(read[1] - 2.5) < 1e-9)
            #expect(Parts.back(Picture.Image(content, in: frame, scale: 1, edge: .extend), .identity) == nil)
            var flat = image
            flat.placement = Matrix<3, 3, Double>(Picture.Transform(rows: [[1, 0, 0], [1, 0, 0]]))
            #expect(Parts.back(flat, .identity) == nil)
        }

        @Test
        func `Every operator and blend mode has a number of its own`() {
            let operators: [W3C.Compositing.Operator] = [
                .clear, .copy, .destination, .sourceOver, .destinationOver, .sourceIn, .destinationIn, .sourceOut, .destinationOut, .sourceAtop, .destinationAtop, .xor, .lighter,
            ]
            let modes: [W3C.Compositing.BlendMode] = [
                .normal, .multiply, .screen, .overlay, .darken, .lighten, .colorDodge, .colorBurn, .hardLight, .softLight, .difference, .exclusion, .hue, .saturation, .color,
                .luminosity,
            ]
            #expect(operators.map { Picture.Renderer.index($0) } == Array(0..<13))
            #expect(modes.map { Picture.Renderer.index($0) } == Array(0..<16))
        }

        @Test
        func `Each encoded level starts at the light the table gives, and not a step before`() {
            let levels = Picture.Renderer.levels
            #expect(levels.count == 255)
            func encoded(_ light: Float) -> UInt8 { Pixel::Pixel.BGRA(linear: light, green: 0, blue: 0, alpha: 1).red }
            for (index, light) in levels.enumerated() {
                #expect(encoded(light) == UInt8(index + 1))
                #expect(encoded(light.nextDown) == UInt8(index))
            }
        }

        @Test
        func `A plan that opens a layer is the plan of the picture that holds it, and a clip given bounds it`() throws {
            let layer = Picture.Layer([Tests.fill(Tests.rectangle(4, 4, 9, 9), Tests.red)], effects: [.blur(.init(deviation: 1))], opacity: 0.5)
            let opened = try Picture.Renderer.Plan(opening: layer, transform: .identity, studio: .dark, over: Self.box)
            #expect(opened == (try Picture.Renderer.Plan([.layer(layer)], transform: .identity, studio: .dark, over: Self.box)))
            #expect(opened.commands.first == .open(0) && opened.commands.last == .composite(0))

            let given = Box(left: 3, top: 3, right: 9, bottom: 60)
            var clipped = try Picture.Renderer.Plan([], transform: .identity, studio: .dark, over: Self.box, given: given)
            #expect(clipped.reach(0, in: Self.box) == Box(left: 3, top: 3, right: 9, bottom: 40))
            clipped.given = nil
            #expect(clipped.reach(0, in: Self.box) == Self.box)
            #expect(given.corners == SIMD4(3, 3, 9, 60))
        }

        @Test
        func `A group's state inside a clip is the clip's share of the one outside, under the group's studio or the one outside`() throws {
            let clip = Picture.Clip(Tests.rectangle(10, 10, 20, 20))
            let outer = try CPU.Canvas.inner(.init(.empty, clip: clip, studio: Tests.studio), Self.state, in: Self.box)
            #expect(outer.studio == Tests.studio)
            #expect(outer.reach(in: Self.box) == Box(left: 9, top: 9, right: 31, bottom: 31))
            #expect(outer.share(9, 15) == 0 && outer.share(10, 15) == 1)
            let inner = try CPU.Canvas.inner(.init(.empty, transform: .translation(Vector([10.5, 0])), clip: clip), outer, in: Self.box)
            #expect(inner.studio == Tests.studio)
            #expect(inner.reach(in: Self.box) == Box(left: 19, top: 9, right: 31, bottom: 31))
            #expect(inner.share(20, 15) == 0.5 && inner.share(25, 15) == 1 && inner.share(30, 15) == 0)
        }

        @Test
        func `The images a picture draws are listed once each, in the order they are met`() {
            let frame = Picture.Plane.Rectangle(llx: 0, lly: 0, urx: 4, ury: 4)
            func image(_ color: Picture.Color) -> Picture.Element {
                .fill(Tests.rectangle(0, 0, 4, 4), .image(.init([Tests.fill(Tests.rectangle(0, 0, 4, 4), color)], in: frame, scale: 1)))
            }
            let found = CPU.Cache.keys(of: [image(Tests.red), image(Tests.blue), image(Tests.red)], under: .dark)
            #expect(found.keys.count == 2)
            #expect(found.order == [0, 1, 0])
        }
    }

    extension `Picture CPU Tests`.`What the renderer in pure Swift hands a graphics card says what it draws itself` {
        static func paned(_ region: Picture.Plane.Region, _ glass: Picture.Glass = .init(.body(.init(index: 1.5, abbe: 30))), _ state: CPU.State = state) -> CPU.Paned? {
            CPU.Paned(.init(region, glass: glass, thickness: 6, boundary: 5), state, in: box)
        }

        @Test
        func `A pane's region is written shape by shape, about its middle`() throws {
            let frame = Picture.Plane.Rectangle(llx: 10, lly: 12, urx: 30, ury: 28)
            let ball = Picture.Plane.Region.ball(.init(center: Tests.at(20, 20), radius: 8))
            let round = try #require(Self.paned(ball))
            #expect(round.steps == 1)
            #expect(round.region == [SIMD4(0, 0, 0, 0), SIMD4(0, 0, 8, 0)])
            let rectangle = try #require(Self.paned(.rectangle(frame, radius: 3)))
            #expect(rectangle.region == [SIMD4(1, 3, 0, 0), SIMD4(0, 0, 10, 8)])
            let soft = try #require(Self.paned(.superellipse(.init(frame, radius: 3, exponent: 4))))
            #expect(soft.region == [SIMD4(2, 3, 4, 0), SIMD4(0, 0, 10, 8)])
            let path = try #require(Self.paned(.path(Tests.rectangle(10, 12, 20, 16))))
            #expect(path.steps == 1 && path.region[0].x == 3)
            #expect(path.region.count == 2 + Int(path.region[0].z))
            let both = try #require(Self.paned(.union([ball, .rectangle(frame, radius: 3)], radius: 2)))
            #expect(both.steps == 3 && both.region[4] == SIMD4(4, 2, 0, 0))
            #expect(Self.paned(.union([], radius: 2)) == nil)
            #expect(Self.paned(.union([ball, .union([], radius: 1)], radius: 2)) == nil)
        }

        @Test
        func `A pane carries its glass, and is none where nothing of it is drawn`() throws {
            let ball = Picture.Plane.Region.ball(.init(center: Tests.at(20, 20), radius: 8))
            let body = try #require(Self.paned(ball))
            #expect(body.model.count == 10 && body.model[2].y == 1 && !body.indices.isEmpty)
            let skin = Picture.Glass(.skin(bend: 3), frost: 2, adaptation: .init(toward: .white, strength: 0.5))
            let bent = try #require(Self.paned(ball, skin))
            #expect(bent.model[2].y == 0 && bent.model[2].z == 3 && bent.indices.isEmpty)
            #expect(bent.model[1].z == 0.5 && bent.deviation == 2 && bent.spread == bent.margin + 8)
            #expect(body.inside.intersection(body.outer) == body.inside)
            let away = Picture.Transform.translation(Vector([900, 0]))
            #expect(Self.paned(ball, skin, .init(transform: away, mask: nil)) == nil)
            #expect(Self.paned(ball, skin, .init(transform: .init(rows: [[0, 0, 0], [0, 0, 0]]), mask: nil)) == nil)
        }

        @Test
        func `A scene is written triangle by triangle, its glass with the solid light runs through`() throws {
            let shade = Picture.Scene.Material.shaded(.init(ramp: .init(evenly: [.black, Tests.red]), direction: Vector([0, 0, 1])))
            let glass = Picture.Glass(.body(.init(index: 1.5, abbe: 30)), frost: 1)
            let shadow = Picture.Glass.Shadow(color: .black, softness: 1, offset: Vector([2, 1]))
            func square(_ side: Double, _ z: Double) throws -> Mesh<Point::Point<3, Double>> {
                try Mesh(vertices: [Point([-side, -side, z]), Point([side, -side, z]), Point([side, side, z]), Point([-side, side, z])], faces: [Polygon(0, 1, 2, 3)])
            }
            var scene = try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.flat(
                [
                    .init(try square(1.8, -8), material: .flat(Tests.blue)), .init(try square(0.5, -7), material: shade),
                    try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.slab(glass, distance: 3),
                    .init(try square(0.4, -3), material: .glass(.init(.skin(bend: 1)))),
                ],
                shadows: [shadow]
            )
            scene.haze = .init(.white, density: 0.1)
            let staged = try #require(CPU.Staged(scene, Self.state, in: Self.box))
            #expect(CPU.Staged.levels(scene) == [1, 0] && staged.frosts == [1, 0])
            let opaque = staged.opaque.rows.count / 7
            #expect(!staged.opaque.isEmpty && staged.opaque.rows.count.isMultiple(of: 7) && opaque == 4)
            #expect(Set(staged.opaque.numbers) == Set((0..<Int32(opaque))))
            #expect(staged.opaque.offsets.last == Int32(staged.opaque.numbers.count))
            #expect(staged.shades.count == 2 && staged.ramps.count == 1)
            #expect(staged.glass.rows.count == 6 * 6 && staged.solids.count == 6 * 4)
            #expect(staged.models.count == 10 * scene.models.count)
            #expect(staged.models[20 + 2].y == 1 && staged.models[30 + 2].y == 0 && staged.models[30 + 2].z == 1)
            #expect(!staged.indices.isEmpty && staged.nodes.count.isMultiple(of: 2))
            #expect(staged.outlined.union(staged.area) == staged.outlined && staged.reach > 2)
            #expect(CPU.Staged.samples > 0 && CPU.Staged.side > 0 && CPU.Staged.fine > 0)
            #expect(CPU.Staged(scene, .init(transform: .translation(Vector([900, 0])), mask: nil), in: Self.box) == nil)
        }

        @Test
        func `Glass whose frost is no number has no level, and a scene without haze has none`() throws {
            let odd = Picture.Glass(.skin(bend: 1), frost: .nan, adaptation: .init(toward: .white, strength: 0.5))
            let staged = try #require(
                CPU.Staged(
                    try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.deep([
                        try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.slab(odd)
                    ]),
                    Self.state,
                    in: Self.box
                )
            )
            #expect(staged.frosts.isEmpty && staged.models[7].w == -1)
            #expect(staged.models[1].z == 0.5)
            #expect(staged.depth.y == 0 && staged.depth.w == 1 && staged.haze == .zero)
        }

        @Test
        func `The lens a scene's glass is written with takes each place to where the renderer draws it`() throws {
            for scene in [
                try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.flat([]),
                try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.deep([]),
            ] {
                let lens = CPU.Lens(scene, .identity)
                let centre = Vector<3, Double>([0.2, -0.1, -5])
                let rows = lens.rows(around: centre, from: Box(left: 3, top: 2, right: 40, bottom: 40))
                let offset = Vector<3, Double>([0.3, 0.4, -0.5])
                func along(_ row: SIMD4<Float>) -> Double {
                    Double(row.x) * offset[0] + Double(row.y) * offset[1] + Double(row.z) * offset[2] + Double(row.w)
                }
                let drawn = try #require(lens.raster(of: centre + offset))
                #expect(abs(along(rows[0]) / along(rows[2]) - (drawn.x - 3)) < 1e-3)
                #expect(abs(along(rows[1]) / along(rows[2]) - (drawn.y - 2)) < 1e-3)
            }
        }

        @Test
        func `The table of spectra lists each spectrum's weights at the place it names, and as the renderer weighs them`() {
            let spectra = CPU.Staged.spectra
            #expect(spectra.places.count == CPU.Spectra.table.count)
            for (place, spectrum) in zip(spectra.places, CPU.Spectra.table) {
                let weights = spectra.weights[Int(place.x)..<Int(place.x + place.y)]
                #expect(Int(place.y) == spectrum.wavelengths.count)
                #expect(Array(weights) == spectrum.weights.map { SIMD4(Float($0.red), Float($0.green), Float($0.blue), 0) })
            }
        }

        @Test
        func `A pixel's lanes are its red, green, blue and alpha`() {
            #expect(Tests.pixel(0.1, 0.2, 0.3, 0.4).lanes == SIMD4(0.1, 0.2, 0.3, 0.4))
        }

        @Test
        func `Glass seen through an eye that flattens it is one unit thick`() throws {
            let scene = try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.flat([])
            let body = try #require(
                CPU.Body(
                    `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.ball(.init(.body(.init(index: 1.5)))),
                    eye: Matrix(rows: [[0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 0], [0, 0, 0, 1]]),
                    lens: .init(scene, .identity),
                    scale: 1
                )
            )
            #expect(body.thickness == 1)
        }
    }
#endif
