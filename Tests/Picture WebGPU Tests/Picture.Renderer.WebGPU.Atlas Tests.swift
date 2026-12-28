#if WebGPU
    import Picture
    import Picture_Sample
    import Testing

    @testable import Picture_CPU
    @testable import Picture_WebGPU

    @Suite
    struct `Picture.Renderer.WebGPU.Atlas Tests` {
        typealias Covered = Picture.Renderer.WebGPU.Covered

        static func half(_ value: Float) -> UInt32 { UInt32(Float16(value).bitPattern) }

        static let square = Picture.Renderer.CPU.Box(left: 0, top: 0, right: 4, bottom: 4)

        static func covered(_ coverage: Covered.Coverage) -> Covered {
            Covered(paint: .solid(.white), area: square, coverage: coverage)
        }

        @Test
        func `Two words are a pixel of four halves, and one word a pixel of four bytes`() {
            let words = [Self.half(0.25) | Self.half(0.5) << 16, Self.half(1) | Self.half(0.75) << 16]
            #expect(Picture.Renderer.WebGPU.Canvas.pixels(words) == [Picture.Pixel(color: .init(red: 0.25, green: 0.5, blue: 1), alpha: 0.75)])
            let encoded = Picture.Renderer.WebGPU.Canvas.encoded([0xFF_30_20_10])
            #expect(encoded.map { [$0.blue, $0.green, $0.red, $0.alpha] } == [[0x10, 0x20, 0x30, 0xFF]])
        }

        @Test
        func `A rectangle's coverage is worked out from its sides, without a page`() throws {
            let edges = Picture.Renderer.Edges(ends: [SIMD4(1.25, 1, 1.25, 3.5), SIMD4(3, 3.5, 3, 1)], evenOdd: false)
            let atlas = Picture.Renderer.WebGPU.Atlas([Self.covered(.edges(edges))], columns: 4, rows: 4)
            let expected: [Float] = [0, 0, 0, 0, 0, 0.75, 1, 0, 0, 0.75, 1, 0, 0, 0.375, 0.5, 0]
            #expect(atlas.pages.isEmpty)
            let same = try atlas.apart([], from: [expected])
            #expect(same == (worst: 0, held: 1))
            let other = try atlas.apart([], from: [[Float](repeating: 0, count: 16)])
            #expect(other == (worst: 1, held: 1))
        }

        @Test(arguments: [(false, Float(1)), (true, 0)])
        func `Coverage read from a page is the winding under the rule of the shape`(evenOdd: Bool, twice: Float) throws {
            let edges = Picture.Renderer.Edges(ends: [SIMD4(0, 0, 0, 4), SIMD4(4, 4, 2, 2), SIMD4(2, 2, 4, 0)], evenOdd: evenOdd)
            let shares = [Float](repeating: 0.5, count: 16)
            let atlas = Picture.Renderer.WebGPU.Atlas([Self.covered(.computed(shares)), Self.covered(.edges(edges))], columns: 4, rows: 4)
            var words = [UInt32](repeating: 0, count: atlas.pages.count * atlas.columns * atlas.rows * 2)
            for (spot, winding) in zip(atlas.spots, [Float(0.5), -2]) {
                let spot = try #require(spot)
                let page = try #require(spot.page)
                for row in 0..<4 {
                    for column in 0..<4 { words[((page * atlas.rows + spot.top + row) * atlas.columns + spot.left + column) * 2] = Self.half(winding) }
                }
            }
            let same = try atlas.apart(words, from: [shares, [Float](repeating: twice, count: 16)])
            #expect(same == (worst: 0, held: 2))
            let other = try atlas.apart(words, from: [shares, [Float](repeating: 0.25, count: 16)])
            #expect(other == (worst: abs(twice - 0.25), held: 2))
        }

        @Test
        func `Only two upright edges facing each other are a rectangle`() {
            func sides(_ first: SIMD4<Float>, _ second: SIMD4<Float>) -> SIMD4<Float>? { Self.covered(.edges(.init(ends: [first, second], evenOdd: false))).sides }
            #expect(sides(SIMD4(3, 3.5, 3, 1), SIMD4(1.25, 1, 1.25, 3.5)) == SIMD4(1.25, 1, 3, 3.5))
            #expect(sides(SIMD4(0, 0, 1, 4), SIMD4(4, 4, 4, 0)) == nil)
            #expect(sides(SIMD4(0, 0, 0, 4), SIMD4(4, 4, 3, 0)) == nil)
            #expect(sides(SIMD4(0, 0, 0, 4), SIMD4(4, 4, 4, 1)) == nil)
            #expect(sides(SIMD4(0, 0, 0, 4), SIMD4(4, 3, 4, 0)) == nil)
            #expect(sides(SIMD4(4, 0, 4, 4), SIMD4(4, 4, 4, 0)) == nil)
            #expect(Self.covered(.computed([])).sides == nil)
        }

        @Test
        func `A shape of no size and one with too few shares have no spot, and a share not given counts as none`() throws {
            let flat = Covered(paint: .solid(.white), area: .empty, coverage: .computed([]))
            let atlas = Picture.Renderer.WebGPU.Atlas([flat, Self.covered(.computed([1, 1]))], columns: 4, rows: 4)
            #expect(atlas.spots.map { $0 == nil } == [true, true])
            #expect(atlas.pages.isEmpty)
            let edges = Picture.Renderer.Edges(ends: [SIMD4(0, 0, 0, 4), SIMD4(4, 4, 4, 0)], evenOdd: false)
            let whole = Picture.Renderer.WebGPU.Atlas([Self.covered(.edges(edges))], columns: 4, rows: 4)
            #expect(try whole.apart([], from: [[1]]) == (worst: 1, held: 1))
        }

        @Test
        func `A shape's key tells apart its path, its rule and its pen, by two numbers`() {
            func key(_ shape: Picture.Shape) -> Covered.Key { .init(shape, .identity, Self.square) }
            let plain = Picture.Shape(Picture.Sample.triangle, fill: .init(.solid(.white)))
            let others = [
                Picture.Shape(Picture.Sample.rectangle(0, 0, 4, 4), fill: .init(.solid(.white))),
                Picture.Shape(Picture.Sample.triangle, fill: .init(.solid(.white), rule: .evenodd)),
                Picture.Shape(Picture.Sample.triangle, fill: .init(.solid(.white)), stroke: .init(.solid(.white), pen: .init(width: 1, join: .round, cap: .butt))),
            ]
            #expect(key(plain) == key(Picture.Shape(Picture.Sample.triangle, fill: .init(.solid(Picture.Sample.red)))))
            #expect(key(plain).first != key(plain).second)
            for other in others {
                #expect(key(plain) != key(other))
                #expect(key(plain).first != key(other).first)
                #expect(key(plain).second != key(other).second)
            }
            #expect(key(plain) != .init(plain, .identity, .empty))
            #expect(key(plain) != .init(plain, Picture.Transform(rows: [[2, 0, 0], [0, 1, 0]]), Self.square))
        }

        @Test
        func `A shape left out of the pages is as far off as the most it should cover`() throws {
            let nothing = Self.covered(.edges(Picture.Renderer.Edges(ends: [], evenOdd: false)))
            let atlas = Picture.Renderer.WebGPU.Atlas([nothing, nothing], columns: 4, rows: 4)
            let apart = try atlas.apart([], from: [[0, 0.25, 0.125], nil])
            #expect(apart == (worst: 0.25, held: 1))
        }
    }
#endif
