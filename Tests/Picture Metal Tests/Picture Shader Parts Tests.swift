import Matrix
import Numeric
import Shader
import Testing

@testable import Picture_Shader

extension `Shader Tests` {
    @Suite
    struct `Each part of a kernel holds at its limits` {
        typealias Buffers = `Shader Tests`.Buffers
        typealias Cases = `Metal Tests`.Cases

        static let backdrop = Painter.Pixel(SIMD4<Float>(0.1, 0.2, 0.3, 0.5))
        static let pixel = Painter.Pixel(SIMD4<Float>(0.6, 0.3, 0, 0.75))

        static func near(_ one: Painter.Pixel, _ other: Painter.Pixel, _ reach: Float = 1e-5) -> Bool {
            let away = one.vector - other.vector
            return Swift.max(away.max(), -away.min()) <= reach
        }
    }
}

extension `Shader Tests`.`Each part of a kernel holds at its limits` {
    @Test(arguments: Cases.names)
    func `A kernel changes nothing for a place past its target`(name: String) {
        let test = Cases.named(name, columns: 34, rows: 20)
        var wider = test
        wider.columns += 3
        if test.rows > 1 { wider.rows += 2 }
        #expect(wider.swift() == test.swift())
        var beside = test
        for number in test.written { beside.arguments[number] = [UInt8](repeating: 0x3C, count: (test.arguments[number]?.count ?? 0) + 64) }
        let past = UInt32(name == "threshold" || name == "flood" ? test.columns - 3 : test.columns)
        beside.run = { arguments, _ in test.single(arguments, .init(column: past, row: 0)) }
        #expect(beside.swift() == test.written.map { beside.arguments[$0] ?? [] })
    }

    @Test
    func `Each number of an operator and of a blend is the one it names`() {
        let operators: [W3C.Compositing.Operator] = [
            .clear, .copy, .destination, .sourceOver, .destinationOver, .sourceIn, .destinationIn, .sourceOut, .destinationOut, .sourceAtop,
            .destinationAtop, .xor, .lighter,
        ]
        for (number, wanted) in operators.enumerated() { #expect(W3C.Compositing.Operator(shader: Int32(number)) == wanted) }
        let blends: [W3C.Compositing.BlendMode] = [
            .normal, .multiply, .screen, .overlay, .darken, .lighten, .colorDodge, .colorBurn, .hardLight, .softLight, .difference, .exclusion, .hue,
            .saturation, .color, .luminosity,
        ]
        for (number, wanted) in blends.enumerated() {
            #expect(W3C.Compositing.BlendMode(shader: Int32(number)) == wanted)
            let put = Painter.Mode(3, Int32(number), 0.5).put(Self.pixel, over: Self.backdrop)
            #expect(put == Self.pixel.composited(over: Self.backdrop, operator: .sourceOver, blend: wanted, coverage: 0.5))
        }
        #expect(Painter.Mode(12, 0, 1).put(Self.pixel, over: Self.backdrop).alpha == 1)
    }

    @Test
    func `A swirl, a fold, a spoke and a seam have an answer at their edges`() throws {
        #expect(Painter.Effect.swirled(Float(3), 0, radius: 3, angle: 1) == nil)
        #expect(Painter.Effect.swirled(Float(1), 0, radius: 0, angle: 1) == nil)
        #expect(Painter.Effect.swirled(Float(1), 0, radius: 2, angle: 0) == nil)
        #expect(Painter.Effect.swirled(Float(1), 0, radius: 2, angle: .infinity) == nil)
        let turned = try #require(Painter.Effect.swirled(Float(1), 0, radius: 2, angle: 4 * .pi))
        #expect((turned.across + 1).magnitude < 1e-6 && turned.down.magnitude < 1e-6)
        #expect(Painter.Effect.place(Float(1), 0, segments: 0, rotation: 0) == nil)
        #expect(Painter.Effect.place(Float(0), 0, segments: 6, rotation: 0) == nil)
        #expect(Painter.Effect.place(Float.infinity, 0, segments: 6, rotation: 0) == nil)
        #expect(Painter.Effect.mirror(radius: Float(2), within: .pi, sector: 4 * .pi) == 2)
        #expect((Painter.Effect.mirror(radius: Float(2), within: .pi / 6, sector: 2 * .pi / 3) - 1).magnitude < 1e-6)
        #expect(Painter.Effect.spoke(distance: Float(1), odd: true, footprint: 0) == 1)
        #expect(Painter.Effect.spoke(distance: Float(1), odd: false, footprint: 0) == 0)
        #expect(Painter.Effect.spoke(distance: Float(0.25), odd: true, footprint: 1) == 0.75)
        #expect(Painter.Effect.spoke(distance: Float(0.25), odd: false, footprint: 1) == 0.25)
        #expect(Painter.Effect.seam(distance: Float(1), width: 2, footprint: 0) == 1)
        #expect(Painter.Effect.seam(distance: Float(1.5), width: 2, footprint: 0) == 0)
        #expect(Painter.Effect.seam(distance: Float(1), width: 2, footprint: 1) == 0.5)
    }

    @Test
    func `A fold mixes the pixels its side holds, and leaves a place it cannot name`() {
        func mixed(_ x: Float, _ y: Float, _ holds: (Float, Float) -> Bool) -> Float? {
            Painter.Effect.folded(x, y, holds: holds, value: { Float($0 + 10 * $1) }, mixing: { $0 + ($1 - $0) * $2 })
        }
        #expect(mixed(0x1p31, 1) { _, _ in true } == nil)
        var read: [SIMD2<Int>] = []
        _ = Painter.Effect.folded(Float(3), 4, holds: { _, _ in true }, value: { read.append(SIMD2($0, $1)) }, mixing: { _, _, _ in })
        #expect(read == [SIMD2(2, 3), SIMD2(3, 3), SIMD2(2, 4), SIMD2(3, 4)])
        #expect(mixed(1, -0x1p31) { _, _ in true } == nil)
        #expect(mixed(0x1p30, 1) { _, y in y > 1 } == nil)
        #expect(mixed(3.75, 4.5) { x, _ in x < 4 } == 43)
        #expect(mixed(3, 4) { _, _ in true } == nil)
        #expect(mixed(3, 4) { _, _ in false } == nil)
        #expect(mixed(3, 4) { x, _ in x < 3 } == 37)
        #expect(mixed(3, 4) { _, y in y > 4 } == 42.5)
    }

    @Test
    func `What is behind glass is read from the level named, and mixed with the sharp one by its frost`() {
        let box = SIMD4<Int32>(0, 0, 1, 1)
        func colour(_ number: Int) -> SIMD4<Float16> { SIMD4(Float16(number) / 8, 0, 0, 1) }
        var levels: [SIMD4<Int32>] = []
        for number in 0..<5 { levels += [box, box, SIMD4(number == 4 ? 0 : 1, 1, 1, number == 1 ? 1 : 0)] }
        var buffers = Buffers([colour(1)], [colour(2)], [colour(3)], [colour(4)], [colour(8)], levels)
        let (named, frosted, none) = buffers.run { arguments in
            let behind = Painter.Behind(
                before: Painter.Sheet(arguments[4], Painter.Box(box)),
                first: arguments[0],
                second: arguments[1],
                third: arguments[2],
                fourth: arguments[3],
                levels: arguments[5]
            )
            return (
                (0..<4).map { behind.read(Int32($0), 0.5, 0.5, frosting: 1).color.red }, behind.read(1, 0.5, 0.5, frosting: 0.25).color.red,
                [behind.read(-1, 0.5, 0.5, frosting: 1), behind.read(0, .nan, 0.5, frosting: 1), behind.read(0, 0.5, .infinity, frosting: 1), behind.read(4, 0.5, 0.5, frosting: 1)]
            )
        }
        #expect(named == [0.125, 0.25, 0.375, 0.5])
        #expect(frosted == 1 + (0.25 - 1) * 0.25)
        #expect(none.allSatisfy { $0 == .transparent })
    }

    @Test
    func `A region of sides is the region of the box they enclose`() {
        let head = [SIMD4<Float>(3, 0, 4, 0), .zero, SIMD4<Float>(1, 0, 0, 0), SIMD4<Float>(0, 0, 3, 2), .zero, SIMD4<Float>(0, 0, 2, 0)]
        let sides = [SIMD4<Float>(-3, -2, 3, -2), SIMD4<Float>(3, -2, 3, 2), SIMD4<Float>(3, 2, -3, 2), SIMD4<Float>(-3, 2, -3, -2)]
        for (x, y) in [(Float(0.5), Float(0.25)), (2.5, 0), (5, 1), (0, -4), (6, 5), (-4, -3)] {
            func distance(_ values: [SIMD4<Float>], _ steps: Int32) -> Float {
                var buffers = Buffers(values)
                return buffers.run { Painter.Region.sample($0[0], steps, x, y).x }
            }
            let enclosed = distance([SIMD4(3, 0, 4, 0), .zero] + sides, 1)
            #expect((enclosed - distance([head[2], head[3]], 1)).magnitude < 1e-5, "\(x) \(y)")
            #expect((distance([.zero, head[5]], 1) - ((x * x + y * y).squareRoot() - 2)).magnitude < 1e-5)
            #expect((distance([SIMD4(2, 2, 2, 0), SIMD4(0, 0, 2, 2)], 1) - distance([.zero, head[5]], 1)).magnitude < 1e-4)
            #expect(distance([], 0) == .infinity)
        }
        #expect(Painter.Region.length(3, 4) == 5)
    }

    @Test
    func `A model leaves a pixel alone where nothing changes it`() {
        func model<Value>(_ tint: SIMD4<Float>, _ tone: SIMD4<Float>, _ body: SIMD4<Float> = .zero, _ divisor: SIMD4<Float> = .zero, _ read: (Painter.Model) -> Value) -> Value {
            var buffers = Buffers([SIMD4<Float>](repeating: .zero, count: 10) + [tint, tone, body, .zero, SIMD4(2, 0, 0, 1), SIMD4(0, 3, 0, 0), divisor, .zero, .zero, .zero])
            return buffers.run { read(Painter.Model(words: $0[0], number: 1)) }
        }
        #expect(model(.zero, SIMD4(1, 1, 0, 0)) { $0.adapted(Self.pixel) } == Self.pixel)
        let grey = model(.zero, SIMD4(1, 0, 0, 0)) { $0.adapted(Self.pixel) }
        #expect(grey.color.red == grey.color.green && grey.color.green == grey.color.blue && grey.alpha == Self.pixel.alpha)
        #expect(model(.zero, SIMD4(2, 1, 0, 0)) { $0.adapted(Self.pixel) }.color.red == 0.75)
        #expect(model(.zero, SIMD4(1, 1, 0.5, 0)) { $0.adapted(.transparent) } == .transparent)
        #expect(model(.zero, SIMD4(1, 1, 1, 1)) { $0.adapted(Self.pixel) }.color.red > Self.pixel.color.red)
        #expect(model(.zero, .zero) { $0.coated(Self.pixel, through: 1) } == Self.pixel)
        let tint = SIMD4<Float>(0, 0.5, 0, 1)
        #expect(model(tint, .zero) { $0.coated(Self.pixel, through: 0) } == Self.pixel)
        #expect(Self.near(model(tint, .zero) { $0.coated(Self.pixel, through: 1) }, Painter.Pixel(tint)))
        let thin = model(tint / 2, .zero, SIMD4(-1, 0, 0, 0)) { $0.coated(.transparent, through: 1) }
        #expect((thin.alpha - (1 - Shader.Math.exp(-1))).magnitude < 1e-6)
        #expect(model(.zero, .zero, .zero, SIMD4(0, 0, 1, 0)) { $0.raster(Vector([1, 1, -1])) } == nil)
        #expect(model(.zero, .zero, .zero, SIMD4(0, 0, 1, 0)) { $0.raster(Vector([1, 1, 2])) } == Point(x: 1.5, y: 1.5))
        #expect(model(.zero, .zero) { $0.flat(Vector([1, 1, 2])) } == Point(x: 3, y: 3))
    }

    @Test
    func `Haze thickens with depth, told as a depth or as its inverse`() {
        func hazed(_ depth: SIMD4<Float>, _ at: Float) -> Float {
            var words = [SIMD4<Float>](repeating: .zero, count: 11)
            words[5] = depth
            words[6] = SIMD4(1, 1, 1, 1)
            var buffers = Buffers(words)
            return buffers.run { Painter.Stage($0, 0).hazed(Painter.Pixel(SIMD4<Float>(0, 0, 0, 1)), depth: at) }.color.red
        }
        #expect(hazed(SIMD4(0, 0, 2, 0), 3) == 0)
        #expect(hazed(SIMD4(0, 0.5, 2, 0), 0) == 0)
        #expect(hazed(SIMD4(0, 0.5, 2, 1), 0) == 1)
        let (near, far) = (hazed(SIMD4(0, 0.5, 2, 0), 1), hazed(SIMD4(0, 0.5, 2, 0), 2))
        #expect(0 < near && near < far && far < 1)
        #expect(hazed(SIMD4(0, 0.5, 2, 1), 0.5) == far)
    }

    @Test
    func `A shadow is hard without softness and half at its edge with it`() {
        let hard = Painter.Cast(values: SIMD4(0.5, 0, 0, 0))
        #expect([Float(-1), 0, 1].map(hard.portion) == [0.5, 0.5, 0])
        var test = Cases.named("shadowed", columns: 20, rows: 20)
        test.bind(2, [Float](repeating: -1, count: 1600))
        var stage = Cases.stage(Cases.box(20, 20), inner: Cases.box(20, 20))
        stage[4] = Cases.words(SIMD4(4, 16, 2, 0))
        test.bind(1, stage)
        for (cast, wide) in [(SIMD4<Float>(0.7, 0, 1.25, 0), true), (SIMD4(0.7, 0, 0, 1.25), false)] {
            test.bind(5, cast)
            let made = test.swift()[0]
            #expect(made[0..<8] == test.arguments[0]![0..<8])
            let next = wide ? 8..<16 : 160..<168
            #expect(made[next] != test.arguments[0]![next])
        }
        let soft = Painter.Cast(values: SIMD4(0.5, 2, 0, 0))
        #expect(soft.portion(0) == 0.25)
        #expect(soft.portion(-1e4) == 0.5 && soft.portion(1e4) < 1e-30)
        #expect(soft.portion(-1) > 0.25 && soft.portion(1) < 0.25)
    }

    @Test(arguments: ["shadowed", "paneShadowed body"])
    func `A shadow cast past the canvas changes nothing`(name: String) {
        var test = Cases.named(name, columns: 80, rows: 60)
        for cast in [SIMD4<Float>(0.7, 0, 1000, 0), SIMD4(0.7, 0, -1000, 0), SIMD4(0.7, 0, 0, 1000), SIMD4(0.7, 0, 0, -1000)] {
            test.bind(5, cast)
            #expect(test.swift()[0] == test.arguments[0]!)
        }
        test.bind(5, SIMD4<Float>(0.7, 0, 0, 0))
        #expect(test.swift()[0] != test.arguments[0]!)
    }

    @Test(arguments: [0, 1, 2, 3, 4])
    func `A light of one channel is added, and no light changes nothing`(channel: Int) {
        var light = SIMD4<Float>.zero
        if channel < 4 { light[channel] = 0.5 }
        var test = Cases.named("lit", columns: 16, rows: 16)
        test.bind(2, [SIMD4<Float>(8, 8, 0.001, 0), light])
        test.bind(3, [Int32(0), 1])
        test.bind(4, [Int32(0)])
        test.bind(0, [SIMD4<Float16>](repeating: SIMD4(0.25, 0.25, 0.25, 0.75), count: 256))
        test.bind(5, [Float](repeating: 1, count: 63))
        let made = test.swift()[0].withUnsafeBytes { unsafe [SIMD4<Float16>]($0.bindMemory(to: SIMD4<Float16>.self)) }
        var wanted = SIMD4<Float16>(0.25, 0.25, 0.25, 0.75)
        if channel < 4 { wanted[channel] = channel == 3 ? 1 : 0.75 }
        #expect(made[6 * 16 + 6] == wanted)
    }

    @Test
    func `A hard light ends where its radius does`() {
        var test = Cases.named("lit", columns: 16, rows: 16)
        var stage = Cases.stage(Cases.box(16, 16), inner: Cases.box(16, 16))
        stage[7] = SIMD4(1, 0, 0, 1)
        test.bind(1, stage)
        test.bind(2, [SIMD4<Float>(4.5, 4.5, 0.5, 0), SIMD4<Float>(0.5, 0, 0, 0)])
        test.bind(3, [Int32(0), 1])
        test.bind(4, [Int32(0)])
        test.bind(0, [SIMD4<Float16>](repeating: .zero, count: 256))
        test.bind(5, [Float](repeating: 1, count: 256))
        let made = test.swift()[0].withUnsafeBytes { unsafe [SIMD4<Float16>]($0.bindMemory(to: SIMD4<Float16>.self)) }
        #expect((0..<9).map { made[4 * 16 + $0].x } == [0, 0, 0, 0.5, 0.5, 0.5, 0, 0, 0])
    }

    @Test
    func `A gradient past the table is the one of its lattice`() {
        let wholes = [SIMD4<Float>](repeating: SIMD4(9, 9, 9, 0), count: 27)
        var buffers = Buffers(wholes, [SIMD4<Float>](repeating: .zero, count: 8), [SIMD2<UInt64>(3, 4)], [SIMD4<UInt32>(5, 5, 5, 0)], [SIMD4<Int32>(2, 2, 2, 0)])
        var table = Buffers([SIMD4<Float>](repeating: .zero, count: 8), [SIMD2<UInt64>(3, 4)], [SIMD4<UInt32>(5, 5, 5, 0)], [SIMD4<Int32>(2, 2, 2, 0)])
        table.run { Painter.Lattice($0).run(over: .init(columns: 8, rows: 1)) }
        let made: [SIMD4<Float>] = table.values(0)
        buffers.bytes[0] = Buffers(made + wholes).bytes[0]
        for (x, y, z) in [(Float(5.25), Float(5.5), Float(5.75)), (6.25, 5.5, 5.75), (5.25, 6.5, 5.75), (5.25, 5.5, 6.75), (4.25, 4.5, 4.75)] {
            let (held, free) = buffers.run { arguments in
                let origin = SIMD4<UInt32>(5, 5, 5, 0)
                return (
                    Painter.Gradients(seed: .init(3, 4), table: arguments[0], origin: origin, size: SIMD4(2, 2, 2, 0)).value(x, y, z),
                    Painter.Gradients(seed: .init(3, 4), table: arguments[0], origin: origin, size: .zero).value(x, y, z)
                )
            }
            #expect(held == free && held.magnitude < 2, "\(x) \(y) \(z)")
        }
    }

    @Test
    func `A gradient without a stop is nothing`() {
        var buffers = Buffers([Float(0)], [Float(0)], [SIMD4<Float>(1, 1, 1, 1)])
        let read = buffers.run { arguments in
            (0..<2).map { Painter.Stops(bounds: arguments[0], reciprocals: arguments[1], pixels: arguments[2], start: 0, count: $0).pixel(at: 0.5) }
        }
        #expect(read == [.transparent, Painter.Pixel(SIMD4<Float>(1, 1, 1, 1))])
    }

    @Test
    func `What was gathered is its mean, and its sum where nothing was weighed`() {
        var gathered = Painter.Gathered()
        gathered.sum = SIMD4(0.5, 0.25, 0, 0.5)
        #expect(gathered.pixel == Painter.Pixel(SIMD4<Float>(0.5, 0.25, 0, 0.5)))
        gathered.total = 2
        #expect(gathered.pixel == Painter.Pixel(SIMD4<Float>(0.25, 0.125, 0, 0.25)))
    }

    @Test
    func `A silhouette holds a facet as far as the farthest, and none behind it`() {
        for (depth, wanted) in [(Float(0.5), UInt8(1)), (0.625, 0)] {
            var stage = Cases.stage(SIMD4(0, 0, 8, 8), inner: SIMD4(0, 0, 8, 8))
            stage[5].x = 0.5
            let corners = [SIMD4<Float>(0, 0, depth, 1), SIMD4<Float>(8, 0, depth, 1), SIMD4<Float>(0, 8, depth, 1)]
            let none = [SIMD4<Float>.zero]
            var buffers = Buffers([UInt8](repeating: 7, count: 256), stage, corners + none + none + none, [Int32(0), 1], [Int32(0)], none, [Int32(0), 0], [Int32(0)], [SIMD4<Int32>(0, 0, 8, 8)])
            buffers.run { Painter.Silhouette($0).run(at: .init(column: 1, row: 1)) }
            #expect(buffers.bytes[0][17] == wanted)
        }
    }

    @Test
    func `A level is the count of bounds a component reaches`() {
        let bounds = (0..<255).map { (Float($0) + 0.5) / 255 }
        var buffers = Buffers(bounds)
        let levels = buffers.run { arguments in
            let levels = Painter.Levels(bounds: arguments[0])
            return [-1, 0, bounds[0], 0.5, bounds[253], bounds[254], 2].map { levels.level($0) } + [levels.encoded(Painter.Pixel(SIMD4<Float>(1, 0.5, 0, 0))).x]
        }
        #expect(levels == [0, 0, 1, 128, 254, 255, 255, 0])
        let encoded = buffers.run { Painter.Levels(bounds: $0[0]).encoded(Painter.Pixel(SIMD4<Float>(0.25, 0.5, 0, 0.5))) }
        #expect(encoded == SIMD4(0, 128, 64, 128))
    }

    @Test
    func `A sheet read at no place, or without a pixel, is transparent`() {
        var buffers = Buffers([SIMD4<Float16>(1, 1, 1, 1)])
        let read = buffers.run { arguments in
            let sheet = Painter.Sheet(arguments[0], Painter.Box(SIMD4(0, 0, 1, 1)))
            return [
                sheet.sample(.nan, 0.5), sheet.sample(0.5, .infinity), Painter.Sheet(arguments[0], Painter.Box(.zero)).sample(0.5, 0.5), sheet[1, 0], sheet[0, -1],
            ]
        }
        #expect(read.allSatisfy { $0 == .transparent })
        #expect(buffers.run { Painter.Sheet($0[0], Painter.Box(SIMD4(0, 0, 1, 1))).sample(0.5, 0.5) }.alpha == 1)
    }

    @Test
    func `A child has each of its grains, one after another`() {
        let shapes = (0..<4).map { SIMD4<Float>(1.5 + Float($0), 0.2, 0, 0) }
        func seed(_ number: Int) -> SIMD4<Float> { Cases.words(SIMD4(Int32(number) + 1, 0, 7, 0)) }
        var child = [SIMD4<Float>](repeating: .zero, count: 20)
        child[8] = SIMD4(1, 0, 0, 0)
        child[9] = SIMD4(0, 1, 0, 0)
        for number in 0..<4 {
            child[10 + number] = shapes[number]
            child[14 + number] = seed(number)
        }
        for count in 0...4 {
            child[18] = Cases.words(SIMD4(0, Int32(count), 0, 0))
            var buffers = Buffers(child)
            var wanted = Self.pixel
            for number in 0..<count {
                wanted = Painter.Grain.pixel(wanted, at: Point(x: 3.5, y: 8.5), size: shapes[number].x, amount: 0.2, seed: .init(UInt64(number) + 1, 7))
            }
            #expect(buffers.run { Painter.Child($0, 0).grained(Self.pixel, 3, 8) } == (count > 0 ? wanted.stored : wanted), "\(count)")
        }
    }

    @Test
    func `A child outside its box leaves what is under it, where its mode asks`() {
        func words(_ vector: SIMD4<Int32>) -> SIMD4<Float> { Cases.words(vector) }
        for within in [Int32(0), 1] {
            var child = [SIMD4<Float>](repeating: .zero, count: 20)
            child[0] = words(SIMD4(0, 0, 1, 1))
            child[1] = words(SIMD4(1, 0, 0, within))
            child[19] = SIMD4(1, 0, 0, 0)
            var buffers = Buffers(child, [SIMD4<Float16>(1, 1, 1, 1)], [Float(1)])
            let put = buffers.run { arguments in
                Painter.Child(arguments, 0).put(over: Self.backdrop, arguments[1], veil: arguments[1], cover: arguments[2], 1, 0)
            }
            #expect(put == (within == 0 ? .transparent : Self.backdrop))
        }
    }

    @Test
    func `A warp without a sector keeps its spokes even and its seam at the centre`() {
        let box = SIMD4<Int32>(-8, -8, 8, 8)
        let half = SIMD4<Float16>(0.5, 0.5, 0.5, 1)
        func warped(_ kind: SIMD4<Int32>, _ values: [SIMD4<Float>]) -> [SIMD4<Float16>] {
            var buffers = Buffers([SIMD4<Float16>](repeating: half, count: 256), [box], [SIMD4<Float16>](repeating: .zero, count: 256), [box], [kind], values)
            buffers.run { Painter.Warp($0).run(over: .init(columns: 17, rows: 17)) }
            return buffers.values(2)
        }
        let map = [SIMD4<Float>(1, 0, 0, 0), SIMD4(0, 1, 0, 0), SIMD4(1, 0, 0, 0), SIMD4(0, 1, 0, 0)]
        let seamed = warped(SIMD4(5, 1, 1, 0), map + [SIMD4(0, 0, 0.5, 4), SIMD4(0, 1, 0, 1), SIMD4(1, 0, 0, 1)])
        #expect(seamed[8 * 16 + 8] == SIMD4(1, 0, 0, 1))
        #expect(seamed[8 * 16 + 14] == half)
        #expect(seamed.count { $0 == SIMD4(1, 0, 0, 1) } == 12)
        let still = warped(SIMD4(1, 0, 0, 0), [SIMD4(0, 0, .infinity, 0)])
        #expect(still.allSatisfy { $0 == .zero })
        let swirled = warped(SIMD4(3, 0, 0, 0), map + [SIMD4(2, 3, 0, 0)])
        #expect(swirled[0] == half)
    }

    @Test
    func `A drift or a map without an end draws nothing`() {
        let box = SIMD4<Int32>(0, 0, 1, 1)
        var shifted = Buffers([box], [box])
        shifted.textures = [.init(pixels: [SIMD4(1, 1, 1, 1)], columns: 1, rows: 1), .init(pixels: [SIMD4(.infinity, 0, 0, 0)], columns: 1, rows: 1)]
        #expect(shifted.drawn(Painter.Shifted.self, columns: 1, rows: 1) == [.zero])
        shifted.textures[1].pixels = [.zero]
        #expect(shifted.drawn(Painter.Shifted.self, columns: 1, rows: 1) == [SIMD4(1, 1, 1, 1)])

        for across in [Float.infinity, 1] {
            var print = Buffers(
                [SIMD4<Float16>.zero],
                [box],
                [box],
                [Float(1)],
                [Float(1)],
                [box],
                [Int32(0)],
                [SIMD4<Float16>(1, 1, 1, 1)],
                [box],
                [SIMD4<Float>(across, 0, 0, 0)],
                [SIMD4<Float>(0, 1, 0, 0)],
                [SIMD4<Int32>.zero],
                [SIMD4<Float>.zero]
            )
            print.textures = [.init(pixels: [SIMD4(1, 0, 0, 0)], columns: 1, rows: 1), .init(pixels: [SIMD4(1, 1, 1, 1)], columns: 1, rows: 1)]
            #expect(print.drawn(Painter.Print.self, columns: 1, rows: 1) == [across == 1 ? SIMD4(1, 1, 1, 1) : .zero])
        }
    }

    @Test
    func `A facet is lit by its normal toward the eye and by its sheen, and unlit without a surface`() {
        func red(_ corners: [SIMD4<Float>], normal: SIMD4<Float>, sheen: SIMD4<Float>) -> Float {
            let facet = corners + [normal, normal, normal, SIMD4<Float>.zero]
            var buffers = Buffers(
                [SIMD4<Float16>.zero],
                [SIMD4<Float>](repeating: .zero, count: 11),
                facet,
                [Int32(0), 1],
                [Int32(0)],
                [SIMD4<Float>(0, 0, 1, 1), sheen],
                [Float(0), 2],
                [Float(0), 0.5],
                [SIMD4<Float>(0, 0, 0, 1), SIMD4<Float>(1, 1, 1, 1)],
                [Float(1)]
            )
            return buffers.run { Painter.Staged($0).color(0, 1, 1) }.color.red
        }
        let corners = [SIMD4<Float>(0, 0, 0, 1), SIMD4<Float>(10, 0, 0, 1), SIMD4<Float>(0, 10, 0, 1)]
        let level = SIMD4<Float>(0, 0, 2, 0)
        #expect(red(corners, normal: level, sheen: SIMD4(0.5, 3, 0, 2)) == 0.5)
        #expect(red(corners, normal: level, sheen: SIMD4(0.5, 0, 0, 2)) == 0.75)
        #expect(red(corners, normal: SIMD4(0, 0, -2, 0), sheen: SIMD4(0.5, 3, 0, 2)) == 0.5)
        #expect(red(corners, normal: SIMD4(2, 0, 0, 0), sheen: SIMD4(0.5, 3, 0, 2)) == 0.25)
        #expect(red([corners[0], corners[0], corners[0]], normal: level, sheen: SIMD4(0.5, 0, 0, 2)) == 0)
        #expect(red(corners.map { SIMD4($0.x, $0.y, 0, 0) }, normal: level, sheen: SIMD4(0.5, 0, 0, 2)) == 0)
    }

    @Test
    func `Three traces agree only where they left alike and landed on one line`() {
        func trace(_ x: Float, _ y: Float, _ change: (inout Painter.Gathered) -> Void = { _ in }) -> Painter.Gathered {
            var made = Painter.Gathered()
            made.seen = true
            made.strongest = 1
            made.leaves = 2
            made.depth = 1
            made.direction = Vector([0, 0, -1])
            made.place = Point(x: x, y: y)
            change(&made)
            return made
        }
        let (own, brief, extent) = (trace(1, 0), trace(0, 0), trace(2, 0))
        #expect(Painter.Seeing.agreeing(own, brief, extent))
        #expect(Painter.Seeing.agreeing(brief, brief, brief))
        #expect(!Painter.Seeing.agreeing(trace(1, 3), brief, brief))
        #expect(!Painter.Seeing.agreeing(trace(1, 1.5), brief, extent))
        #expect(!Painter.Seeing.agreeing(trace(4, 0), brief, extent))
        #expect(!Painter.Seeing.agreeing(trace(-1, 0), brief, extent))
        let changes: [(inout Painter.Gathered) -> Void] = [
            { $0.seen = false }, { $0.leaves = 3 }, { $0.depth = 2 }, { $0.strongest = 0.5 }, { $0.direction = Vector([0, 1, -1]) },
        ]
        for (number, change) in changes.enumerated() {
            #expect(!Painter.Seeing.agreeing(own, trace(0, 0, change), extent), "\(number)")
            #expect(!Painter.Seeing.agreeing(own, brief, trace(2, 0, change)), "\(number)")
        }
        #expect(!Painter.Seeing.agreeing(trace(1, 0) { $0.strongest = 0 }, trace(0, 0) { $0.strongest = 0 }, trace(2, 0) { $0.strongest = 0 }))
    }

    @Test
    func `Traces agree up to a twentieth of the strongest, and not at the narrowest angle`() {
        func trace(_ x: Float, _ strongest: Float, _ direction: Vector<3, Float>) -> Painter.Gathered {
            var made = Painter.Gathered()
            made.seen = true
            made.strongest = strongest
            made.direction = direction
            made.place = Point(x: x, y: 0)
            return made
        }
        let down = Vector<3, Float>([0, 0, -1])
        #expect(Painter.Seeing.agreeing(trace(1, 20, down), trace(0, 19, down), trace(2, 19, down)))
        let narrowest = Vector<3, Float>([0, 0.2007532, -2])
        #expect(narrowest.dot(down) / narrowest.length == 0.995)
        #expect(!Painter.Seeing.agreeing(trace(1, 20, down), trace(0, 20, narrowest), trace(2, 20, down)))
        #expect(!Painter.Seeing.agreeing(trace(1, 20, down), trace(0, 20, down), trace(2, 20, narrowest)))
        let within = Vector<3, Float>([0, 0.2, -2])
        #expect(Painter.Seeing.agreeing(trace(1, 20, down), trace(0, 20, within), trace(2, 20, within)))
        #expect(!Painter.Seeing.agreeing(trace(1, 20, down), trace(0, 18.75, down), trace(2, 20, down)))
        #expect(!Painter.Seeing.agreeing(trace(1, 20, down), trace(0, 20, down), trace(2, 18.75, down)))
    }

    static func seeing<Value>(
        _ index: SIMD4<Float> = SIMD4(1.5, 1.55, 1.45, 1),
        depth: Float = -1,
        own: Point<2, Float>? = Point(x: 0, y: 0),
        divisor: Float = 1,
        _ body: (Painter.Seeing, Painter.Spectra) -> Value
    ) -> Value {
        let box = SIMD4<Int32>(-8, -8, 8, 8)
        let model = [
            SIMD4<Float>.zero, SIMD4(1, 1, 0, 0), .zero, SIMD4(0, 0, 0, depth), SIMD4(1, 0, 0, 0), SIMD4(0, 1, 0, 0), SIMD4(0, 0, 0, divisor), .zero, index, SIMD4(2, 0, 0, 0),
        ]
        var stage = [SIMD4<Float>](repeating: .zero, count: 11)
        stage[10] = SIMD4(0.5, 0.5, 0.5, 0)
        let counts = (0...32).map { SIMD2<Int32>(0, $0 == 32 ? 3 : $0 > 1 ? 2 : 1) }
        var buffers = Buffers(
            stage,
            model,
            [SIMD4<Float16>](repeating: SIMD4(0.25, 0.5, 0.75, 1), count: 256),
            [box, box, SIMD4<Int32>(16, 16, 1, 0)],
            [Float](repeating: 1.5, count: 8),
            [SIMD4<Float>](repeating: SIMD4(1, 1, 1, 1) / 3, count: 8),
            counts,
            [SIMD4<Float>.zero]
        )
        return buffers.run { arguments in
            let behind = Painter.Behind(
                before: Painter.Sheet(arguments[2], Painter.Box(box)),
                first: arguments[2],
                second: arguments[2],
                third: arguments[2],
                fourth: arguments[2],
                levels: arguments[3]
            )
            let seeing = Painter.Seeing(
                behind: behind,
                lights: Painter.Lights(stage: Painter.Stage(arguments, 0), lights: arguments[7]),
                model: Painter.Model(words: arguments[1], number: 0),
                level: 0,
                frosting: 1,
                point: Point(x: 0, y: 0),
                own: own
            )
            return body(seeing, Painter.Spectra(indices: arguments[4], weights: arguments[5], counts: arguments[6]))
        }
    }

    @Test
    func `Only a ray that goes down from a known place reads what is behind`() {
        let down = Refraction.Trace<Float>.Ray(origin: Vector([1, 2, 0]), direction: Vector([0, 0, -1]))
        let up = Refraction.Trace<Float>.Ray(origin: Vector([1, 2, 0]), direction: Vector([0, 0, 1]))
        #expect(Self.seeing { seeing, _ in seeing.read(down) } == Point(x: 1, y: 2))
        #expect(Self.seeing { seeing, _ in seeing.read(up) } == nil)
        #expect(Self.seeing(divisor: -1) { seeing, _ in seeing.read(down) } == nil)
        #expect(Self.seeing(own: nil) { seeing, _ in seeing.read(down) } == nil)
        #expect(Self.seeing { seeing, _ in seeing.model.indices } == 2)
        let reds = Self.seeing { seeing, _ in
            [Float(1), 0.5].map { portion in
                var own = Painter.Gathered()
                own.portion = portion
                own.weight = 0.5
                own.mirror = SIMD4(0.75, 0.5, 0.25, 1)
                return seeing.contribution(own, at: Point(x: 0, y: 0)).x
            }
        }
        #expect(reds == [0.125, 0.25])
    }

    static func traces(_ index: SIMD4<Float>, x: Float, depth: Float = -1, tilt: Float = 0, lost: Int? = nil) -> Int {
        seeing(index, depth: depth) { seeing, spectra in
            var traces = 0
            let ray = Refraction.Trace<Float>.Ray(origin: Vector([x, 0, 0]), direction: Vector([0, 0, -1]))
            _ = spectra.pixel(seeing, entering: ray, normal: Vector([tilt, 0, (1 - tilt * tilt).squareRoot()])) { ray in
                let entered = ray.depth == 1 && ray.inside
                if entered { traces += 1 }
                guard entered, traces == lost else { return nil }
                return .init(distance: 0.5, normal: Vector([0.681998, 0, 0.731354]))
            }
            return traces
        }
    }

    @Test
    func `A ray is traced again for its colours only where they part by a quarter of a pixel`() {
        #expect(Self.traces(SIMD4(1.5, 1.75, 1.25, 0), x: 4) == 1)
        #expect(Self.traces(SIMD4(1.5, 1.75, 1.25, 1), x: 0.125) == 1)
        #expect(Self.traces(SIMD4(1.5, 1.75, 1.25, 1), x: 0.25) == 3)
        #expect(Self.traces(SIMD4(1.5, 1.75, 1.25, 1), x: 4) == 3)
        #expect(Self.traces(SIMD4(1.5, 1.5, 1.5, 1), x: 4, lost: 1) == 1)
        #expect(Self.traces(SIMD4(1.5, 1.5, 1.5, 1), x: 4, depth: -1e25, tilt: 0.5) == 1)
        #expect(Self.traces(SIMD4(1.5, 1.52, 1.48, 1), x: 4, lost: 2) == 2)
        #expect(Self.traces(SIMD4(1.5, 1.52, 1.48, 1), x: 40, lost: 2) == 2)
        #expect(Self.traces(SIMD4(1.5, 1.52, 1.48, 1), x: 40, lost: 3) == 3)
        #expect(Self.traces(SIMD4(1.5, 1.75, 1.25, 1), x: 4, depth: -1e25, tilt: 0.5) == 6)
    }

    @Test
    func `A ray meets a triangle a hair past its edge, past its least reach, and none beside it`() {
        let nodes = [SIMD4<Float>(-9, -9, -9, 0), SIMD4<Float>(9, 9, 9, 1)]
        func met(_ x: Float, _ y: Float, _ direction: Vector<3, Float> = Vector([0, 0, -1]), least: Float = 0, normal: SIMD4<Float> = SIMD4(0, 0, 4, 0)) -> Refraction.Trace<Float>.Surface? {
            var buffers = Buffers(nodes, [SIMD4<Float>(0, 0, 0, 0), SIMD4<Float>(1, 0, 0, 0), SIMD4<Float>(0, 1, 0, 0), normal, normal, normal])
            return buffers.run { Painter.Solids(nodes: $0[0], triangles: $0[1]).next(root: 0, least: least, .init(origin: Vector([x, y, 1]), direction: direction)) }
        }
        #expect(met(0.25, 0.25)?.distance == 1 && met(0.25, 0.25)?.normal == Vector([0, 0, 1]))
        #expect(met(-1e-5, 0.25) != nil && met(0.25, -1e-5) != nil)
        #expect(met(-2e-5, 0.25) == nil && met(0.25, -2e-5) == nil && met(0.75, 0.75) == nil)
        #expect(met(0.25, 0.25, least: 1) == nil && met(0.25, 0.25, least: 0.5) != nil)
        #expect(met(0.25, 0.25, Vector([1, 0, 0])) == nil)
        #expect(met(0.25, 0.25, normal: .zero)?.normal == Vector([0, 0, 1]))
        #expect(met(0.25, 0.25, normal: SIMD4(3, 0, 4, 0))?.normal == Vector([0.6, 0, 0.8]))
    }

    @Test
    func `A ray along the foot of a pane meets its edge`() {
        var buffers = Buffers([SIMD4<Float>.zero, SIMD4<Float>(0, 0, 2, 0)])
        let met = buffers.run { arguments in
            let pane = Painter.Pane(region: Painter.Region(values: arguments[0], steps: 1), profile: Painter.Profile(values: SIMD4(0.5, 0.5, 2, 1)))
            return [Float(0), 1].map { pane.next(least: 1e-4, .init(origin: Vector([0.5, 0, 0]), direction: Vector([1, 0, 0]), inside: $0 == 1)) }
        }
        #expect(met[0] == nil)
        #expect(((met[1]?.distance ?? 0) - 1.5).magnitude < 1e-3)
    }

    @Test
    func `A ray that rises under a pane's rim meets the rim's round, before its top and its edge`() {
        var buffers = Buffers([SIMD4<Float>.zero, SIMD4<Float>(0, 0, 2, 0)])
        let met = buffers.run { arguments in
            Painter.Pane(region: Painter.Region(values: arguments[0], steps: 1), profile: Painter.Profile(values: SIMD4(0.5, 0.5, 2, 1)))
                .next(least: 1e-4, .init(origin: Vector([1.5, 0, 0]), direction: Vector([0.6, 0, 0.8]), inside: true))
        }
        #expect(((met?.distance ?? 0) - 0.5).magnitude < 1e-3)
        #expect(((met?.normal[0] ?? 0) - 0.6).magnitude < 1e-2 && ((met?.normal[2] ?? 0) - 0.8).magnitude < 1e-2)
    }

    @Test
    func `A light's bars hide its middle only where the light has bars`() {
        func seen(barred: Float) -> Painter.Pixel {
            var stage = [SIMD4<Float>](repeating: .zero, count: 11)
            stage[9].w = 1
            let light = [SIMD4<Float>(0.75, 0.5, 0.25, 0), SIMD4(0, 0, 1, 1), SIMD4(1, 0, 0, 1), SIMD4(0, 1, 0, barred), SIMD4(2, 2, 0.5, 0)]
            var buffers = Buffers(stage, light)
            return buffers.run { Painter.Lights(stage: Painter.Stage($0, 0), lights: $0[1]).mirrored(Vector([0, 0, 1])) }
        }
        #expect(seen(barred: 0) == Painter.Pixel(color: .init(red: 0.75, green: 0.5, blue: 0.25), alpha: 1))
        #expect(seen(barred: 1) == Painter.Pixel(color: .init(red: 0, green: 0, blue: 0), alpha: 1))
    }

    static let varied: [(name: String, sum: Double)] = [("sight", 4.5383), ("infinite", 6.2252), ("level", 5.0943)]

    @Test(arguments: varied)
    func `Glass seen along its rays, without shares and without a normal is what was recorded`(name: String, wanted: Double) {
        var test = Cases.named("glazed body", columns: 170, rows: 90)
        var model = Cases.model(body: true)
        model[7].y = 1
        if name == "sight" { test.bind(8, model) }
        var rows: [SIMD4<Float>] = Buffers(test, [2]).values(0)
        for row in rows.indices where row % 6 < 3 && name == "infinite" { rows[row].w = 0 }
        for row in rows.indices where row % 6 > 2 && name == "level" { rows[row] = SIMD4(0, 0, 0, rows[row].w) }
        test.bind(2, rows)
        let buffers = test.swift()
        let made = buffers[0]
        #expect(made != test.arguments[0])
        #expect(made != Cases.named("glazed body", columns: 170, rows: 90).swift()[0])
        let sum = test.weighed(buffers)
        #expect((sum - wanted).magnitude < 0x1p-6, "\(name) \(sum)")
    }
}
