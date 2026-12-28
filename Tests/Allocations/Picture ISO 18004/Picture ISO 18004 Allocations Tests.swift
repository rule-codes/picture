#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import ISO_18004
    import Picture
    import Picture_ISO_18004
    import Testing

    extension Allocations {
        static let handSymbol: ISO.`18004`.Symbol? = ISO.`18004`.Symbol([1, 2, 3], level: .low)

        @Test
        func `ISO.18004.Symbol.marks allocates 1`() {
            #expect(Self.handSymbol != nil)
            // CEILING: The returned array of the three corners.
            Self.record("ISO.`18004`.Symbol.marks", expected: 1) { if let symbol = Self.handSymbol { Benchmark.consume(symbol.marks) } }
        }

        @Test
        func `ISO.18004.Symbol.dots(at:side:ink:bare:) allocates 431`() {
            #expect(Self.handSymbol != nil)
            // CEILING: One path and one boxed element per block and per dark module, and the growth of the returned array and the set of marked modules.
            Self.record("ISO.`18004`.Symbol.dots(at:side:ink:bare:)", expected: 431) {
                if let symbol = Self.handSymbol { Benchmark.consume(symbol.dots(at: Picture.Plane.Point<2>([0, 0]), side: 100, ink: .black)) }
            }
        }
    }
#endif
