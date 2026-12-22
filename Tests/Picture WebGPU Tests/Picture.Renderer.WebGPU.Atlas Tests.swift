#if WebGPU
    import Picture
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
        func `A rectangle's coverage is worked out from its sides, without a page`() {
            let edges = Picture.Renderer.Edges(ends: [SIMD4(1.25, 1, 1.25, 3.5), SIMD4(3, 3.5, 3, 1)], evenOdd: false)
            let atlas = Picture.Renderer.WebGPU.Atlas([Self.covered(.edges(edges))], columns: 4, rows: 4)
            let expected: [Float] = [0, 0, 0, 0, 0, 0.75, 1, 0, 0, 0.75, 1, 0, 0, 0.375, 0.5, 0]
            #expect(atlas.pages.isEmpty)
            let same = atlas.apart([], from: [expected])
            #expect(same == (worst: 0, held: 1))
            let other = atlas.apart([], from: [[Float](repeating: 0, count: 16)])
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
            let same = atlas.apart(words, from: [shares, [Float](repeating: twice, count: 16)])
            #expect(same == (worst: 0, held: 2))
            let other = atlas.apart(words, from: [shares, [Float](repeating: 0.25, count: 16)])
            #expect(other == (worst: abs(twice - 0.25), held: 2))
        }

        @Test
        func `A shape left out of the pages is as far off as the most it should cover`() {
            let nothing = Self.covered(.edges(Picture.Renderer.Edges(ends: [], evenOdd: false)))
            let atlas = Picture.Renderer.WebGPU.Atlas([nothing, nothing], columns: 4, rows: 4)
            let apart = atlas.apart([], from: [[0, 0.25, 0.125], nil])
            #expect(apart == (worst: 0.25, held: 1))
        }
    }
#endif
