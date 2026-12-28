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
                try line.replace(x: 40, y: 0, with: Picture.Color.white.pixel)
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
        func `Grain is the same for a pixel beside the columns it was made for as for one within them`() throws {
            let effect = Picture.Effect.grain(.init(seed: .init(3, 4), amount: 0.5, size: 3))
            let step = try #require(try CPU.Step.steps(effect, .identity, .identity).first)
            guard case .tone(let make) = step else {
                Issue.record("grain is no tone")
                return
            }
            let grey = Picture.Color.white.pixel
            let (near, wide) = (make(10..<12), make(0..<40))
            for y in 0..<7 {
                for x in 0..<40 {
                    let alone = make(x..<(x + 1))(x, y, grey)
                    #expect(near(x, y, grey) == alone, "\(x) \(y)")
                    #expect(wide(x, y, grey) == alone, "\(x) \(y)")
                }
            }
        }

        @Test
        func `A wide blur is drawn on fewer pixels, over a grid that holds the box and its reach; a narrow one is not`() throws {
            #expect([1, 7.9, 8, 15, 16, 40].map(Picture.Renderer.Reduction.factor) == [1, 1, 2, 2, 4, 8])
            #expect(Picture.Renderer.Reduction.factor(Double(Box.reach)) == nil && Picture.Renderer.Reduction.factor(Double(Box.reach).nextDown) != nil)
            let box = Box(left: -13, top: 5, right: 90, bottom: 60)
            #expect(try Picture.Renderer.Reduction(.init(deviation: 3), under: .identity, over: box) == nil)
            let wide = Picture.Transform(rows: [[2, 0, 0], [0, 0.5, 0]])
            let reduction = try #require(try Picture.Renderer.Reduction(.init(deviation: 9), under: wide, over: box))
            #expect(reduction.factors == (4, 1))
            for (made, deviation): (CPU.Spread, Double) in [(reduction.across, (324.0 - 15.0 / 12 - 16.0 / 6).squareRoot() / 4), (reduction.down, 4.5)] {
                let (taps, expected) = (try #require(made.taps), try #require(CPU.Spread(deviation: deviation)?.taps))
                #expect(taps.offsets == expected.offsets && taps.parameters == expected.parameters)
            }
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
            for (frequency, phase) in [(.infinity, 0), (1e9, 0), (0x1p35, 0), (.nan, 0), (0.25, 0x1p41), (0.25, .infinity)] as [(Double, Double)] {
                #expect(Picture.Renderer.Lattice(Self.box, back: back, frequency: frequency, phase: phase).count == 0, "\(frequency), \(phase)")
            }
        }

        @Test
        func `A lattice of as many cells as are allowed is made, and one of a row more is not`() {
            func cells(_ width: Int, _ height: Int) -> Int {
                let back = (across: SIMD4<Float>(1, 0, 0, 0), down: SIMD4<Float>(0, 1, 0, 0))
                return Picture.Renderer.Lattice(Box(left: 0, top: 0, right: width, bottom: height), back: back, frequency: 1, phase: 0).count
            }
            #expect(cells(416, 409) == 421 * 414 * 6)
            #expect(cells(416, 411) == 0)
            #expect(cells(394, 433) == Picture.Renderer.Lattice.points)
            #expect(Picture.Renderer.Lattice.cells(from: -0x1p40, through: 0) == nil && Picture.Renderer.Lattice.cells(from: (-0x1p40).nextUp, through: 0) != nil)
        }

        @Test
        func `A grid of fewer pixels stands on the multiples of its factor that a whole division gives`() throws {
            func floored(_ value: Int, _ factor: Int) -> Int { value >= 0 ? value / factor * factor : -((-value + factor - 1) / factor * factor) }
            for (left, right) in [(-13, 90), (0, 1), (7, 8), (-64, -1), (Int(-0x3FFF_FF00), 0x3FFF_FF00)] {
                for deviation in [8.0, 16, 21.5, 40, 1000, 0x1p29] {
                    let box = Box(left: left, top: -right, right: right, bottom: -left)
                    let reduction = try #require(try Picture.Renderer.Reduction(.init(deviation: deviation), under: .identity, over: box))
                    let factor = reduction.factors.across
                    let margin = (reduction.across.reach + 2) * factor
                    #expect(deviation / Double(factor) >= 4 && deviation / Double(factor) < 8)
                    #expect(reduction.left == floored(box.left - margin, factor))
                    #expect(reduction.top == floored(box.top - margin, factor))
                    #expect(reduction.columns == (box.right + margin - reduction.left + factor - 1) / factor)
                    #expect(reduction.rows == (box.bottom + margin - reduction.top + factor - 1) / factor)
                }
            }
        }

        @Test(arguments: [0x1p30, 1e300, .infinity] as [Double])
        func `A blur wider than any box is unsupported, either way`(deviation: Double) {
            for transform in [Picture.Transform(rows: [[1, 0, 0], [0, 0, 0]]), Picture.Transform(rows: [[0, 0, 0], [0, 1, 0]])] {
                #expect(throws: Picture.Renderer.Error.unsupported) {
                    try Picture.Renderer.Reduction(.init(deviation: deviation), under: transform, over: Self.box)
                }
            }
        }

        @Test
        func `A blur whose spread either way is no number is unsupported`() {
            for transform in [Picture.Transform(rows: [[.nan, 0, 0], [0, 1, 0]]), Picture.Transform(rows: [[1, 0, 0], [0, .nan, 0]])] {
                #expect(throws: Picture.Renderer.Error.unsupported) {
                    try Picture.Renderer.Reduction(.init(deviation: 10), under: transform, over: Self.box)
                }
            }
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
            #expect(Parts.size(.init(content, in: frame, scale: 8191.9, samples: 64)) == nil)
            #expect(try #require(Parts.size(.init(content, in: frame, scale: 32, samples: 64))) == (128, 96))
            let (wide, tall) = (Picture.Plane.Rectangle(llx: 0, lly: 0, urx: 4, ury: 0.001), Picture.Plane.Rectangle(llx: 0, lly: 0, urx: 0.001, ury: 4))
            for (rectangle, size) in [(wide, (32_764, 9)), (tall, (9, 32_764))] {
                #expect(Parts.size(.init(content, in: rectangle, scale: 8192)) == nil)
                #expect(try #require(Parts.size(.init(content, in: rectangle, scale: 8191))) == size)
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
            let flat = try Picture.Renderer.Plan(opening: layer, transform: .init(rows: [[0, 0, 0], [0, 0, 0]]), studio: .dark, over: Self.box)
            #expect(flat.commands == [.open(0), .composite(0)])
            #expect(flat.sheets.map(\.box) == [Self.box, .empty])

            let given = Box(left: 3, top: 3, right: 9, bottom: 60)
            var clipped = try Picture.Renderer.Plan([], transform: .identity, studio: .dark, over: Self.box, given: given)
            #expect(clipped.reach(0, in: Self.box) == Box(left: 3, top: 3, right: 9, bottom: 40))
            #expect(clipped.reach(1, in: Self.box) == Self.box && clipped.reach(-1, in: Self.box) == Self.box)
            #expect(clipped.beneath(0).isEmpty && clipped.beneath(1).isEmpty && clipped.beneath(-1).isEmpty)
            clipped.given = nil
            #expect(clipped.reach(0, in: Self.box) == Self.box)
            #expect(given.corners == SIMD4(3, 3, 9, 60))
            clipped.states[0].clip = .clip(7)
            #expect(clipped.reach(0, in: Self.box) == Self.box)
        }

        @Test
        func `A plan ends a group's clip after what the group draws, and tones a sheet where it stands`() throws {
            let shape = Picture.Shape(Tests.rectangle(2, 2, 9, 9), fill: .init(.solid(.white)))
            let group = Picture.Group([.shape(shape)], clip: .init(Tests.rectangle(4, 4, 9, 9)))
            let clipped = try Picture.Renderer.Plan([.group(group)], transform: .identity, studio: .dark, over: Self.box)
            #expect(clipped.commands == [.clip(0), .shape(shape, on: 0, state: 1), .unclip(0)])
            let layer = Picture.Layer([.shape(shape)], effects: [.threshold(.init())])
            let away = Picture.Group([.layer(layer)], clip: .init(Tests.rectangle(50, 50, 9, 9)))
            #expect(try Picture.Renderer.Plan([.group(away)], transform: .identity, studio: .dark, over: Self.box).commands == [.clip(0), .unclip(0)])
            let whole = try Picture.Renderer.Plan([.layer(layer)], transform: .identity, studio: .dark, over: Self.box, whole: true)
            #expect(whole.commands == [.layer(layer, on: 0, state: 0)] && whole.sheets.count == 1)
            let toned = try Picture.Renderer.Plan([.layer(layer)], transform: .identity, studio: .dark, over: Self.box)
            #expect(toned.sheets.count == 2)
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
            #expect(path.region[0] == SIMD4(3, 0, 5, 0) && path.region[1] == .zero)
            #expect(path.region.dropFirst(2) == [SIMD4(-10, -8, 10, -8), SIMD4(10, -8, 10, 8), SIMD4(10, 8, -10, 8), SIMD4(-10, 8, -10, -8), SIMD4(-10, -8, -10, -8)])
            let both = try #require(Self.paned(.union([ball, .rectangle(frame, radius: 3)], radius: 2)))
            #expect(both.steps == 3 && both.region[4] == SIMD4(4, 2, 0, 0))
            #expect(Self.paned(.union([], radius: 2)) == nil)
            #expect(Self.paned(.union([ball, .union([], radius: 1)], radius: 2)) == nil)
        }

        @Test
        func `A corner of no number is written as the shape without it, and a neck without end as no pane`() throws {
            let frame = Picture.Plane.Rectangle(llx: 10, lly: 12, urx: 30, ury: 28)
            let square = try #require(Self.paned(.rectangle(frame, radius: .nan)))
            #expect(square.region == [SIMD4(1, 0, 0, 0), SIMD4(0, 0, 10, 8)])
            let round = try #require(Self.paned(.superellipse(.init(frame, radius: 3, exponent: .nan))))
            #expect(round.region == [SIMD4(2, 3, 2, 0), SIMD4(0, 0, 10, 8)])
            let ball = Picture.Plane.Region.ball(.init(center: Tests.at(20, 20), radius: 8))
            #expect(try #require(Self.paned(.union([ball, ball], radius: .nan))).region[4] == SIMD4(4, 0, 0, 0))
            #expect(Self.paned(.union([ball, ball], radius: .infinity)) == nil)
        }

        @Test
        func `A pane of clear light has no dispersion, and one without a shape or with a shadow without end is not drawn`() throws {
            let ball = Picture.Plane.Region.ball(.init(center: Tests.at(20, 20), radius: 8))
            let plain = try #require(Self.paned(ball, .init(.body(.init(index: 1.5, abbe: .infinity)))))
            #expect(plain.model[8].w == 0)
            #expect(try #require(Self.paned(ball)).model[8].w == 1)
            #expect(CPU.Slab.bounds(of: .init(.path(.init(subpaths: [])), glass: .init()), .identity) == .empty)
            let endless = Picture.Glass.Shadow(softness: .infinity)
            #expect(CPU.Slab.bounds(of: .init(ball, glass: .init(), shadows: [endless]), .identity) == .empty)
        }

        @Test
        func `The coarse distances of a pane bound the true ones, and bound nothing outside their box`() {
            let region = Picture.Plane.Region.ball(.init(center: Tests.at(20, 20), radius: 8))
            let coarse = CPU.Slab.Coarse(region, over: Self.box, .identity, scale: 1)
            for (x, y) in Tests.positions(40, 40) {
                let bound = coarse.bound(Int(x), Int(y))
                let distance = region.distance(to: Tests.at(Double(x) + 0.5, Double(y) + 0.5))
                #expect(bound.lower <= distance && distance <= bound.upper && bound.upper - bound.lower < 12)
            }
            for (x, y) in [(-12, 0), (0, -12), (44, 0), (0, 44)] {
                let bound = coarse.bound(x, y)
                #expect(bound == (-.infinity, .infinity))
            }
        }

        @Test
        func `A frost is blurred on a grid that is coarser the softer it is, up to the pixels a sheet may hold`() throws {
            let area = Box(left: 1, top: 1, right: 9, bottom: 9)
            #expect(try [0, 5.9, 6, 9, 24, 100].map { try CPU.Frost.Grid(over: area, deviation: $0).factor } == [1, 1, 2, 3, 8, 8])
            let grid = try CPU.Frost.Grid(over: area, deviation: 6)
            #expect(grid.box == Box(left: -28, top: -28, right: 37, bottom: 37) && grid.width == 33 && grid.height == 33)
            let side = (1 << 13) - 4
            let most = try CPU.Frost.Grid(over: Box(left: 0, top: 0, right: side, bottom: side), deviation: 0)
            #expect(most.width * most.height == CPU.limit)
            #expect(throws: Picture.Renderer.Error.unsupported) { try CPU.Frost.Grid(over: Box(left: 0, top: 0, right: side + 1, bottom: side), deviation: 0) }
        }

        @Test
        func `A frost seen straight on is the blur alone, and seen edge on the picture alone`() throws {
            var canvas = CPU.Canvas(Box(left: 0, top: 0, right: 16, bottom: 16), repeating: .transparent)
            canvas.update(canvas.box) { x, y, _ in Tests.pixel(Float((x * 7 + y * 3) % 11) / 11, Float((x * 5 + y) % 13) / 13, Float(x) / 17, 1) }
            let frost = try CPU.Frost(canvas, over: canvas.box, deviation: 1.3)
            for (x, y) in Tests.positions(16, 16) {
                let (across, down) = (Double(x) + 0.5, Double(y) + 0.5)
                #expect(frost.read(across, down, frosting: 1) == frost.read(across, down))
                #expect(frost.read(across, down, frosting: 0) == canvas[Int(x), Int(y)])
            }
        }

        @Test
        func `A frost without pixels is transparent everywhere`() {
            let nothing = Box(left: 0, top: 0, right: 0, bottom: 0)
            let frost = CPU.Frost(box: nothing, valid: nothing, factor: 1, raster: .empty, clear: nil)
            #expect(frost.read(0, 0) == .transparent)
            #expect(frost.read(3.5, -2, frosting: 0.5) == .transparent)
        }

        @Test
        func `A layer of no opacity number is never idle and keeps nothing, and one flattened has no steps`() throws {
            #expect(!CPU.Sheet.keeps(.init([], opacity: .nan)))
            #expect(!CPU.Sheet.idle(.init([], opacity: .nan)))
            #expect(CPU.Sheet.idle(.init([], opacity: 0)))
            #expect(!CPU.Sheet.idle(.init([], opacity: 0.5)))
            #expect(try CPU.Sheet.steps(.init([]), .init(rows: [[0, 0, 0], [0, 0, 0]])) == nil)
        }

        @Test
        func `A sheet's boxes go from what is drawn to the target, each what the next step reads`() throws {
            let layer = Picture.Layer([Tests.fill(Tests.rectangle(10, 10, 4, 4), Tests.red)], effects: [.blur(.init(deviation: 1)), .blur(.init(deviation: 1))])
            let steps = try #require(try CPU.Sheet.steps(layer, .identity))
            let boxes = try CPU.Sheet.boxes(layer, steps, .identity, Self.box)
            #expect(boxes.count == 3)
            #expect(boxes[0] == Box(left: 9, top: 9, right: 15, bottom: 15))
            #expect(boxes[1] == steps[0].support(boxes[0]))
            #expect(boxes[2] == steps[1].support(boxes[1]))
            let wide = Box(left: 0, top: 0, right: 1 << 13, bottom: 1 << 13)
            #expect(try CPU.Sheet.boxes(.init([.scene(try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.flat([]))]), [], .identity, wide) == [wide])
            let wider = Box(left: 0, top: 0, right: (1 << 13) + 1, bottom: 1 << 13)
            #expect(throws: Picture.Renderer.Error.unsupported) {
                try CPU.Sheet.boxes(.init([.scene(try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.flat([]))]), [], .identity, wider)
            }
        }

        @Test
        func `A mask is read as whole coverage where there is none, and as none beside it`() {
            let mask = CPU.Mask(box: Box(left: 1, top: 1, right: 3, bottom: 2), values: [0.25, 0.5])
            let read = unsafe CPU.Mask.reading(mask) { reader in
                [(1, 1), (2, 1), (0, 1), (3, 1), (1, 0), (1, 2)].map { x, y in unsafe reader.row(y).share(x) }
            }
            #expect(read == [0.25, 0.5, 0, 0, 0, 0])
            #expect(unsafe CPU.Mask.reading(nil) { unsafe $0.row(0).share(0) } == nil)
        }

        @Test
        func `Sprites are listed in each tile they touch, and no box has no tile`() {
            let sprites = Picture.Sprites([.init(center: Tests.at(32, 5), radius: 2, color: .white), .init(center: Tests.at(5, 5), radius: 0, color: .white)], profile: .soft)
            let tiles = CPU.Tiles(sprites, .identity, over: Box(left: 0, top: 0, right: 70, bottom: 40))
            #expect(tiles.lists.map(\.count) == [1, 1, 0, 0, 0, 0])
            #expect(tiles.tile(4) == Box(left: 32, top: 32, right: 64, bottom: 40))
            #expect(CPU.Tiles(sprites, .identity, over: .empty).tile(0) == .empty)
        }

        @Test
        func `A silhouette's distance is below zero inside and above it outside, and endless from nothing`() {
            let box = Box(left: 2, top: 3, right: 6, bottom: 7)
            let cells = (0..<64).map { index in (2..<6).contains(index % 8) && (2..<6).contains(index / 8) }
            let silhouette = CPU.Silhouette(box, inside: cells, reach: 4)
            #expect(silhouette.distance(4, 5) == -0.75)
            #expect(silhouette.distance(2.25, 5) == 0.75)
            #expect(silhouette.distance(1.25, 5) == .infinity && silhouette.distance(1.5, 5).isFinite)
            #expect(silhouette.distance(.nan, 5) == .infinity && silhouette.distance(4, .infinity) == .infinity)
            #expect(CPU.Silhouette(.empty, inside: [], reach: 4).distance(0, 0) == .infinity)
            let bare = CPU.Silhouette(box, inside: [], reach: 1)
            #expect(bare.distance(4, 5) == 1.25)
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
            #expect(Set(staged.glass.numbers) == Set(0..<6) && staged.glass.offsets.last == Int32(staged.glass.numbers.count))
            #expect(staged.models.count == 10 * scene.models.count)
            #expect(staged.models[20 + 2].y == 1 && staged.models[30 + 2].y == 0 && staged.models[30 + 2].z == 1)
            #expect(!staged.indices.isEmpty && staged.nodes.count.isMultiple(of: 2))
            #expect(staged.outlined.union(staged.area) == staged.outlined && staged.reach > 2)
            #expect(CPU.Staged.samples > 0 && CPU.Staged.side > 0 && CPU.Staged.fine > 0)
            #expect(CPU.Staged(scene, .init(transform: .translation(Vector([900, 0])), mask: nil), in: Self.box) == nil)
        }

        static func square(_ side: Double, _ z: Double) throws -> Mesh<Point::Point<3, Double>> {
            try Mesh(vertices: [Point([-side, -side, z]), Point([side, -side, z]), Point([side, side, z]), Point([-side, side, z])], faces: [Polygon(0, 1, 2, 3)])
        }

        @Test
        func `Each shaded triangle names the light and the ramp of its own model, and a flat one names none`() throws {
            let first = Picture.Scene.Material.Shade(ramp: .init(evenly: [.black, Tests.red]), direction: Vector([0, 0, 2]), sheen: 0.25, sharpness: 3)
            let second = Picture.Scene.Material.Shade(ramp: .init(evenly: [.white, Tests.blue, .black]), direction: Vector([0, .infinity, 0]), sharpness: 1)
            let scene = try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.flat([
                .init(try Self.square(1, -8), material: .shaded(first)), .init(try Self.square(0.5, -7), material: .flat(Tests.red)),
                .init(try Self.square(0.25, -6), material: .shaded(second)),
            ])
            let staged = try #require(CPU.Staged(scene, Self.state, in: Self.box))
            let stops = staged.ramps.map { Float($0.pixels.count) }
            try #require(stops.count == 2)
            #expect(
                staged.shades == [
                    SIMD4(0, 0, 2, 2), SIMD4(0.25, 3, 0, stops[0]),
                    SIMD4(0, .infinity, 0, 0), SIMD4(0, 1, stops[0], stops[1]),
                ]
            )
            let rows = staged.opaque.rows
            try #require(rows.count == 6 * 7)
            #expect((0..<6).map { rows[$0 * 7 + 3].w } == [0, 0, -1, -1, 1, 1])
            #expect((0..<6).allSatisfy { rows[$0 * 7 + 4].w == 0 && rows[$0 * 7 + 5].w == 0 })
            #expect((0..<6).map { rows[$0 * 7 + 6] } == [.zero, .zero, CPU.components(Tests.red.pixel), CPU.components(Tests.red.pixel), .zero, .zero])
            let lens = CPU.Lens(scene, .identity)
            let corner = try #require(lens.raster(of: Vector([-1, -1, -8])))
            #expect(abs(Double(rows[0].x) + Double(staged.area.left) - corner.x) < 1e-4 && abs(Double(rows[0].y) + Double(staged.area.top) - corner.y) < 1e-4)
        }

        @Test
        func `Each triangle of glass with a body links to its own place in the solid light is traced through`() throws {
            let glass = Picture.Glass(.body(.init(index: 1.5, abbe: 30)))
            let scene = try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.flat([
                .init(try Self.square(1.8, -9), material: .flat(Tests.blue)), try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.ball(glass),
                .init(try Self.square(0.4, -3), material: .glass(.init(.skin(bend: 1)))), try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.slab(glass),
            ])
            let staged = try #require(CPU.Staged(scene, Self.state, in: Self.box))
            let lens = CPU.Lens(scene, .identity)
            func place(_ row: SIMD4<Float>) -> Vector<3, Double> { Vector([Double(row.x), Double(row.y), Double(row.z)]) }
            var links: [Int: [Int]] = [:]
            for triangle in stride(from: 0, to: staged.glass.rows.count, by: 6) {
                let model = Int(staged.glass.rows[triangle + 3].w)
                let link = Int(staged.glass.rows[triangle + 4].w)
                links[model, default: []].append(link)
                #expect(staged.glass.rows[triangle + 5].w == 0)
                guard link >= 0 else { continue }
                let centre = place(staged.models[model * 10 + 3])
                for side in 0..<3 {
                    let drawn = try #require(lens.raster(of: place(staged.solids[link * 6 + side]) + centre))
                    let row = staged.glass.rows[triangle + side]
                    #expect(abs(drawn.x - Double(row.x) - Double(staged.area.left)) < 1e-3 && abs(drawn.y - Double(row.y) - Double(staged.area.top)) < 1e-3)
                    let normal = place(staged.solids[link * 6 + 3 + side])
                    let facing = place(staged.glass.rows[triangle + 3 + side])
                    #expect(normal.dot(facing) > 0.999 * normal.length * facing.length)
                }
            }
            let ball = try #require(links[1]).count
            #expect(links[2] == [-1, -1])
            #expect(links[1]?.sorted() == Array(0..<ball) && links[3]?.sorted() == Array(ball..<(ball + 4)))
            #expect(staged.solids.count == 6 * (ball + 4))
            #expect(staged.models[10 + 9].x == 0 && Int(staged.models[30 + 9].x) * 2 == staged.indices.count)
        }

        @Test
        func `The boxes light is traced through hold every triangle under them`() throws {
            let glass = Picture.Glass(.body(.init(index: 1.5)))
            let staged = try #require(
                CPU.Staged(
                    try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.flat([
                        try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.slab(glass),
                        try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.ball(glass),
                    ]),
                    Self.state,
                    in: Self.box
                )
            )
            let nodes = staged.nodes.count / 2
            let roots = [0, 1].map { Int(staged.models[$0 * 10 + 7].x) }
            #expect(roots[0] == 0 && roots[1] > 0 && roots[1] < nodes)
            func holds(_ node: Int, _ row: SIMD4<Float>) -> Bool {
                let (lower, upper) = (staged.nodes[node * 2], staged.nodes[node * 2 + 1])
                return lower.x <= row.x && lower.y <= row.y && lower.z <= row.z && row.x <= upper.x && row.y <= upper.y && row.z <= upper.z
            }
            var seen: [Int] = []
            func walk(_ node: Int, under above: [Int]) {
                let count = Int(staged.nodes[node * 2 + 1].w)
                let link = Int(staged.nodes[node * 2].w)
                guard count == 0 else {
                    for triangle in link..<(link + count) {
                        seen.append(triangle)
                        for side in 0..<3 { #expect((above + [node]).allSatisfy { holds($0, staged.solids[triangle * 6 + side]) }) }
                    }
                    return
                }
                walk(node + 1, under: above + [node])
                walk(link, under: above + [node])
            }
            for root in roots { walk(root, under: []) }
            #expect(seen.sorted() == Array(0..<(staged.solids.count / 6)))
        }

        @Test(arguments: [(1.0, 9, 6), (0, 5, 2), (0.1, 5, 3), (1e9, 4098, 4098), (.infinity, 4098, 4098)])
        func `Glass is outlined as far as its widest shadow that shows reaches, and no further than 4096 pixels`(_ softness: Double, _ grown: Int, _ reach: Int) throws {
            let glass = Picture.Glass(.skin(bend: 1))
            let shadows: [Picture.Glass.Shadow] = [
                .init(color: .black, softness: softness, offset: Vector([-2, 1])),
                .init(color: Tests.red.with(alpha: 0), softness: 40, offset: Vector([90, 90])),
            ]
            let scene = try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.flat(
                [.init(try Self.square(0.4, -3), material: .glass(glass))],
                shadows: shadows
            )
            let wide = Box(left: -9000, top: -9000, right: 9000, bottom: 9000)
            let staged = try #require(CPU.Staged(scene, Self.state, in: wide))
            #expect(staged.outlined == staged.area.expanded(grown, grown) && staged.reach == reach)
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
