import Testing

extension `Picture CPU Tests` {
    @Suite
    struct `A scene is cut into triangles, and light through its glass is followed, whatever the numbers` {}
}

#if CPU
    import Numeric
    import Refraction

    @testable import Picture
    @testable import Picture_CPU

    extension `Picture CPU Tests`.`A scene is cut into triangles, and light through its glass is followed, whatever the numbers` {
        typealias Tests = `Picture CPU Tests`
        typealias CPU = Picture.Renderer.CPU
        typealias Box = Picture.Renderer.CPU.Box
        typealias Vertex = Point::Point<3, Double>
        typealias Triangle = InlineArray<3, Point::Point<3, Double>>

        static let glass = Picture.Glass(.body(.init(index: 1.5, abbe: 30)))
        static let materials: [Picture.Scene.Material] = [
            .flat(Tests.red), .shaded(.init(ramp: .init(evenly: [.black, .white]), direction: Vector([0, 0, 1]))), .glass(glass),
            .wireframe(Tests.red, width: 1), .points(Tests.red, radius: 1),
        ]

        static func square(_ z: Double) throws -> Mesh<Vertex> {
            try Mesh(vertices: [Vertex([-1, -1, z]), Vertex([1, -1, z]), Vertex([1, 1, z]), Vertex([-1, 1, z])], faces: [Polygon(0, 1, 2, 3)])
        }

        static func triangle(_ corners: [(Double, Double)]) -> Triangle {
            [Point([corners[0].0, corners[0].1, 0]), Point([corners[1].0, corners[1].1, 0]), Point([corners[2].0, corners[2].1, 0])]
        }

        @Test
        func `A model moved to where the camera sees no place has no triangle, whatever it is made of`() throws {
            let nowhere = Matrix<4, 4, Double>(rows: [[1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0], [0, 0, 0, 0]])
            for material in Self.materials {
                func stage(_ transform: Matrix<4, 4, Double>) throws -> CPU.Stage {
                    CPU.Stage(
                        try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.flat([.init(try Self.square(-5), transform: transform, material: material)]),
                        .identity,
                        samples: 4
                    )
                }
                #expect(try stage(.identity).bounds.area > 0)
                let stage = try stage(nowhere)
                #expect(stage.opaque.isEmpty && stage.glass.isEmpty && stage.bounds == .empty)
            }
        }

        @Test
        func `A lens on a frame without a size sees no place`() throws {
            var scene = try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.flat([])
            #expect(CPU.Lens(scene, .identity).raster(of: Vector([0, 0, -5])) != nil)
            scene.viewport = .init(llx: 0, lly: 0, urx: 0, ury: 0)
            let lens = CPU.Lens(scene, .identity)
            #expect(lens.raster(of: Vector([0, 0, -5])) == nil)
            #expect(lens.rows(around: .zero, from: Self.box) == [.zero, .zero, .zero])
        }

        static let box = Box(left: 0, top: 0, right: 96, bottom: 96)

        @Test
        func `A scene moved to where no number reaches takes no room and falls in no tile`() throws {
            let far = Picture.Transform(rows: [[1e308, 0, 1e308], [0, 1e308, 1e308]])
            let scene = try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.flat([.init(try Self.square(-5), material: .flat(Tests.red))])
            let stage = CPU.Stage(scene, far, samples: 4)
            #expect(!stage.opaque.isEmpty && stage.bounds == .empty)
            #expect(CPU.Stage.tiles(stage.opaque, over: Self.box).flatMap(\.triangles) == [])
            #expect(CPU.Lens(scene, far).raster(of: Vector([1, 1, -5])) == nil)
        }

        @Test
        func `A triangle is listed only in the tiles it touches, and one without an inside in each its box covers`() {
            let half = Self.triangle([(1, 1), (90, 1), (1, 90)])
            let turned = Self.triangle([(1, 1), (1, 90), (90, 1)])
            let flat = Self.triangle([(1, 1), (45, 45), (90, 90)])
            let listed = CPU.Stage.tiles([half, turned, flat], over: Self.box).map(\.triangles)
            #expect(listed == [[0, 1, 2], [0, 1, 2], [0, 1, 2], [0, 1, 2], [0, 1, 2], [2], [0, 1, 2], [2], [2]])
        }

        @Test
        func `A place past the last triangle of a tile names none, and a tile no raster holds has no hit`() {
            #expect(CPU.Stage.number(1, in: [7, 9]) == 9 && CPU.Stage.number(2, in: [7, 9]) == -1)
            let half = Self.triangle([(1, 1), (90, 1), (1, 90)])
            let whole = Box(left: .min, top: .min, right: .max, bottom: .max)
            #expect(CPU.Stage.hits([half], [0], in: whole, samples: 4).isEmpty)
            #expect(CPU.Stage.nearest([half], [0], in: whole, samples: 4).isEmpty)
        }

        @Test
        func `A wire is drawn from where it passes the near plane, and one behind the eye is not`() throws {
            func wires(_ vertices: [Vertex]) throws -> CPU.Stage {
                let mesh = try Mesh(vertices: vertices, faces: [Polygon(0, 1, 2)])
                return CPU.Stage(
                    try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.deep([.init(mesh, material: .wireframe(Tests.red, width: 1))]),
                    .identity,
                    samples: 4
                )
            }
            let whole = try wires([Vertex([-1, -1, -5]), Vertex([1, -1, -5]), Vertex([0, 1, -5])])
            let cut = try wires([Vertex([-1, -1, -5]), Vertex([1, -1, -5]), Vertex([0, 1, 5])])
            #expect(whole.opaque.count == 6 && cut.opaque.count == 6)
            #expect(cut.opaque.allSatisfy { triangle in (0..<3).allSatisfy { triangle[$0][2] >= -1 - 1e-9 && triangle[$0][2] <= 1 } })
            #expect(cut.opaque.contains { triangle in (0..<3).contains { abs(triangle[$0][2] + 1) < 1e-9 } })
            #expect(try wires([Vertex([-1, -1, 5]), Vertex([1, -1, 5]), Vertex([0, 1, 5])]).opaque.isEmpty)
        }

        @Test
        func `A wire without a width, or seen end-on, has no triangle`() throws {
            let end = try Mesh(vertices: [Vertex([0, 0, -5]), Vertex([0, 0, -6]), Vertex([1, 0, -5])], faces: [Polygon(0, 1, 2)])
            func count(_ width: Double) throws -> Int {
                CPU.Stage(
                    try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.flat([.init(end, material: .wireframe(Tests.red, width: width))]),
                    .identity,
                    samples: 4
                ).opaque.count
            }
            #expect(try [count(1), count(0)] == [4, 0])
        }

        @Test
        func `A body without a corner or without glass has no measure, and one no lens shows has nothing behind it`() throws {
            let scene = try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.flat([])
            #expect(CPU.Body(.init(try Self.square(-5), material: .flat(Tests.red)), eye: .identity, lens: .init(scene, .identity), scale: 1) == nil)
            #expect(CPU.Body(.init(.empty, material: .glass(Self.glass)), eye: .identity, lens: .init(scene, .identity), scale: 1) == nil)
            var hidden = scene
            hidden.viewport = .init(llx: 0, lly: 0, urx: 0, ury: 0)
            let slab = try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.slab(Self.glass, distance: 30)
            let shown = try #require(CPU.Body(slab, eye: .identity, lens: .init(scene, .identity), scale: 1))
            let unseen = try #require(CPU.Body(slab, eye: .identity, lens: .init(hidden, .identity), scale: 1))
            #expect(unseen.plane == -5 && abs(shown.plane + 8) < 1e-9)
        }

        @Test
        func `Shares that add up to nothing give the ramp's first colour and no normal`() {
            let shade = Picture.Scene.Material.Shade(ramp: .init(evenly: [Tests.red, .white]), direction: Vector([0, 0, 1]))
            let up = Vector<3, Double>([0, 0, 1])
            let ramp = Picture.Gradient.Ramp(shade.ramp)
            let facet = CPU.Facet(shade: .init(shade), ramp: 0, eye: .identity, normals: [up, up, up], divisors: [1, 1, 1])
            #expect(facet.pixel([0, 0, 0], ramp) == ramp.pixel(at: 0) && facet.pixel([1, 0, 0], ramp) == ramp.pixel(at: 1))
            let corners = CPU.Surface.Corners(normals: [up, up, up], divisors: [1, 1, 1], places: [up, up, up])
            #expect(corners.normal([0, 0, 0]) == .zero && corners.place([0, 0, 0]) == .zero)
            #expect(corners.normal([1, 0, 0]) == up && corners.place([1, 0, 0]) == up)
        }

        @Test
        func `The sight through the eye itself is straight ahead`() throws {
            let lens = CPU.Lens(try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.deep([]), .identity)
            #expect(lens.sight(through: .zero) == Vector([0, 0, -1]) && lens.sight(through: Vector([0, 3, -4])) == Vector([0, 0.6, -0.8]))
        }

        @Test
        func `Light without a direction meets nothing, and light that just left a surface does not meet it again`() {
            let up = Vector<3, Double>([0, 0, 1])
            let places: InlineArray<3, Vector<3, Double>> = [Vector([-1, -1, 0]), Vector([1, -1, 0]), Vector([0, 1, 0])]
            let solid = CPU.Solid([.init(model: 0, glass: Self.glass, normals: [up, up, up], divisors: [1, 1, 1], places: places)], eye: .identity)
            #expect(solid.next(from: up, along: .zero, on: .outside) == nil)
            func met(_ height: Double) -> Double? { solid.next(from: Vector([0, 0, height]), along: Vector([0, 0, -1]), on: .outside)?.distance }
            #expect(met(solid.epsilon) == nil && met(solid.epsilon * 2) == solid.epsilon * 2)
        }

        @Test
        func `A face whose corners have no normal faces the eye`() {
            let places: InlineArray<3, Vector<3, Double>> = [Vector([-1, -1, 0]), Vector([1, -1, 0]), Vector([0, 1, 0])]
            let solid = CPU.Solid([.init(model: 0, glass: Self.glass, normals: [.zero, .zero, .zero], divisors: [1, 1, 1], places: places)], eye: .identity)
            #expect(solid.next(from: Vector([0, 0, 2]), along: Vector([0, 0, -1]), on: .outside)?.normal == Vector([0, 0, 1]))
        }
    }

    extension `Picture CPU Tests`.`A scene is cut into triangles, and light through its glass is followed, whatever the numbers` {
        typealias Gather = Picture.Renderer.CPU.Gather
        @Test
        func `Of two places seen as strongly the first stays, and light that saw none keeps its own colour when moved`() {
            var gather = Gather()
            gather.saw((1, 2), weight: 0.5)
            gather.saw((3, 4), weight: 0.5)
            #expect(gather.place?.x == 1 && gather.place?.y == 2)
            gather.sum = SIMD4(0.25, 0.25, 0.25, 0.5)
            gather.total = 1
            let shading = Picture.Glass.Shading(Self.glass, studio: Tests.studio)
            #expect(gather.moved(to: (9, 9), shading: shading) { _, _ in .transparent } == gather.pixel)
        }

        @Test
        func `Light that would read no place is wholly mirrored, and glass without a thickness coats it once`() {
            let shading = Picture.Glass.Shading(.init(.body(.init(index: 1.5, abbe: 30)), tint: Picture.Color(red: 1, green: 0, blue: 0, alpha: 0.5)), studio: Tests.studio)
            let leaf = Picture.Glass.Trace.Leaf(origin: .zero, direction: Vector([0, 0, -1]), weight: 1, length: 3, depth: 2)
            func gathered(_ read: (x: Double, y: Double)?, thickness: Double) -> Gather {
                var gather = Gather()
                Gather.leaf(leaf, read: read, thickness: thickness, shading: shading, sample: { _, _ in Tests.pixel(0.7, 0.7, 0.7, 1) }, into: &gather)
                return gather
            }
            for place in [(x: Double.nan, y: 0), (x: 0, y: .infinity)] {
                let lost = gathered(place, thickness: 3)
                #expect(lost.place == nil && lost.main == nil && lost.leaves == 1 && lost.sum == gathered(nil, thickness: 3).sum)
            }
            #expect(gathered((0, 0), thickness: 0).sum == gathered((0, 0), thickness: 3).sum)
            #expect(gathered((0, 0), thickness: 0).sum != gathered((0, 0), thickness: 1).sum)
        }

        @Test
        func `Light partly mirrored moves only the share it saw through the glass`() {
            let shading = Picture.Glass.Shading(Self.glass, studio: Tests.studio)
            func moved(_ share: Double) -> Float {
                var gather = `Picture CPU Tests`.`Wavelengths between the ends are placed only where the three traced paths agree`.gather(at: (0, 0), weight: 1)
                gather.main = .init(leaf: .init(origin: .zero, direction: Vector([0, 0, -1]), weight: 1, length: 0, depth: 2), share: share, mirror: Tests.pixel(0.5, 0.5, 0.5, 1), coat: 0)
                gather.sum = SIMD4(0.5, 0.5, 0.5, 1)
                gather.total = 1
                let pixel = gather.moved(to: (1, 0), shading: shading) { x, _ in x > 0 ? Tests.pixel(0.7, 0.7, 0.7, 1) : Tests.pixel(0.3, 0.3, 0.3, 1) }
                return pixel.color.red - 0.5
            }
            #expect(moved(1) > 0.1 && abs(moved(0.25) - moved(1) / 4) < 1e-5)
        }

        static func traced(_ places: [(x: Double, y: Double)?]) -> Int {
            var count = 0
            _ = CPU.Spectra.traced(.init(.init(index: 1.5, abbe: 30)), at: (0, 0)) { _ in
                var gather = Gather()
                gather.place = count < places.count ? places[count] : nil
                count += 1
                return gather
            } placed: { _, _ in
                .transparent
            }
            return count
        }

        @Test
        func `A path is parted into colours once its ends lie a quarter of a pixel apart, and only where all three are read`() throws {
            let indices = CPU.Spectra.Indices(.init(index: 1.5, abbe: 30))
            let parting = (indices.short.value - indices.long.value) / (indices.own.value - 1)
            let quarter = 0.25 / parting
            let edge = try #require([quarter, quarter.nextUp, quarter.nextDown].first { $0 * parting == 0.25 })
            #expect(Self.traced([(edge, 0), (0, 0), (0, 0)]) == 3 && Self.traced([(edge.nextDown.nextDown, 0), (0, 0), (0, 0)]) == 1)
            #expect(Self.traced([(100, 0), nil, (0, 0)]) == 3 && Self.traced([(100, 0), (0, 0), nil]) == 3)
            #expect(Self.traced([(100, 0), (0, 0), (5, 0)]) == 3 + 7)
        }

        @Test
        func `Paths agree up to a twentieth in strength and to a cosine above 0.995, and not without a leaf, a strength or a place`() throws {
            let (short, long) = (
                `Picture CPU Tests`.`Wavelengths between the ends are placed only where the three traced paths agree`.gather(at: (0, 0), weight: 20),
                `Picture CPU Tests`.`Wavelengths between the ends are placed only where the three traced paths agree`.gather(at: (10, 0), weight: 20)
            )
            func agree(_ own: Gather) -> Bool { CPU.Spectra.agreeing(own, short, long) }
            #expect(
                agree(`Picture CPU Tests`.`Wavelengths between the ends are placed only where the three traced paths agree`.gather(at: (5, 0), weight: 19))
                    && !agree(`Picture CPU Tests`.`Wavelengths between the ends are placed only where the three traced paths agree`.gather(at: (5, 0), weight: 18.9))
            )
            let still = [0.0, 5, 10].map { `Picture CPU Tests`.`Wavelengths between the ends are placed only where the three traced paths agree`.gather(at: ($0, 0), weight: 0) }
            #expect(!CPU.Spectra.agreeing(still[1], still[0], still[2]))
            var lost = `Picture CPU Tests`.`Wavelengths between the ends are placed only where the three traced paths agree`.gather(at: (5, 0), weight: 20)
            lost.place = nil
            #expect(!agree(lost))
            #expect(!agree(Gather()))
            let straight = Vector<3, Double>([0, 0, -1])
            let across = (1 - 0.995 * 0.995).squareRoot()
            let leaning = try #require(
                (-8...8).map { Vector<3, Double>([across + Double($0) * across.ulp, 0, -0.995]) }.first { CPU.Spectra.cosine($0, straight) == 0.995 }
            )
            let middle = `Picture CPU Tests`.`Wavelengths between the ends are placed only where the three traced paths agree`.gather(at: (5, 0), weight: 20)
            func holds(_ direction: Vector<3, Double>) -> [Bool] {
                [
                    CPU.Spectra.agreeing(
                        middle,
                        `Picture CPU Tests`.`Wavelengths between the ends are placed only where the three traced paths agree`.gather(at: (0, 0), weight: 20, leaving: direction),
                        long
                    ),
                    CPU.Spectra.agreeing(
                        middle,
                        short,
                        `Picture CPU Tests`.`Wavelengths between the ends are placed only where the three traced paths agree`.gather(at: (10, 0), weight: 20, leaving: direction)
                    ),
                ]
            }
            #expect(holds(leaning) == [false, false] && holds(Vector([across * 0.99, 0, -0.995])) == [true, true])
        }
    }

    extension `Picture CPU Tests`.`A scene is cut into triangles, and light through its glass is followed, whatever the numbers` {
        static let state = CPU.State(transform: .identity, mask: nil)

        @Test
        func `A staged scene says how its camera sees and whether its glass parts light into colours`() throws {
            let still = Picture.Glass(.body(.init(index: 1.5, abbe: .infinity)))
            let view = Box(left: 0, top: 0, right: 40, bottom: 40)
            let flat = try #require(
                CPU.Staged(
                    try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.flat([
                        try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.slab(Self.glass)
                    ]),
                    Self.state,
                    in: view
                )
            )
            let deep = try #require(
                CPU.Staged(
                    try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.deep([
                        try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.slab(still)
                    ]),
                    Self.state,
                    in: view
                )
            )
            #expect(flat.models[7].y == 0 && flat.models[8].w == 1 && !flat.indices.isEmpty)
            #expect(deep.models[7].y == 1 && deep.models[8].w == 0 && deep.indices.isEmpty)
            let (level, steep) = (
                try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.flat([]).camera.projection.coefficients,
                try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.deep([]).camera.projection.coefficients
            )
            #expect(flat.depth.z == Float(-1 / level[2][2]) && flat.depth.w == 0)
            #expect(deep.depth.z == Float(steep[2][3]) && deep.depth.w == 1)
            #expect(abs(flat.depth.x - Float(1 - level[2][3])) < 1e-6 && abs(deep.depth.x - Float(1 + steep[2][2])) < 1e-6)
        }

        @Test
        func `A scene without glass lists none, and no shadow of glass widens it`() throws {
            let shadow = Picture.Glass.Shadow(color: .black, softness: 3, offset: Vector([5, 5]))
            let scene = try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.flat([.init(try Self.square(-5), material: .flat(Tests.red))], shadows: [shadow])
            let staged = try #require(CPU.Staged(scene, Self.state, in: Box(left: 0, top: 0, right: 40, bottom: 40)))
            #expect(staged.glass.isEmpty && !staged.opaque.isEmpty)
            #expect(staged.glass.offsets.isEmpty && staged.glass.numbers.isEmpty)
            #expect(staged.outlined == staged.area.expanded(2, 2) && staged.reach == 2)
        }
    }
#endif
