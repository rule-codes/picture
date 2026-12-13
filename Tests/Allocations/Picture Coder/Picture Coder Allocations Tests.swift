#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Picture_Coder
    import Testing

    extension Allocations {
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let picture1: Picture.Coder.Writer = Picture.Coder.Writer()
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let picture3: Swift.UInt64 = 1
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let picture4: Cardinal = 1
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let picture5: Swift.Double = 1.5

        @Test
        func `Picture.Coder.Writer.cardinal(_:) allocates 1`() {
            var copy = Self.picture1
            Self.record("Picture.Coder.Writer.cardinal(_:)", expected: 1) { Benchmark.consume(copy.cardinal(Self.picture4)) }
        }

        @Test
        func `Picture.Coder.Writer.count(_:) allocates 1`() {
            var copy = Self.picture1
            Self.record("Picture.Coder.Writer.count(_:)", expected: 1) { Benchmark.consume(copy.count(Self.picture4)) }
        }

        @Test
        func `Picture.Coder.Writer.digesting() allocates 1`() {
            Self.record("Picture.Coder.Writer.digesting()", expected: 1) { Benchmark.consume(Picture.Coder.Writer.digesting()) }
        }

        @Test
        func `Picture.Coder.Writer.double(_:) allocates 1`() {
            var copy = Self.picture1
            Self.record("Picture.Coder.Writer.double(_:)", expected: 1) { Benchmark.consume(copy.double(Self.picture5)) }
        }

        @Test
        func `Picture.Coder.Writer.number(_:) allocates 1`() {
            var copy = Self.picture1
            Self.record("Picture.Coder.Writer.number(_:)", expected: 1) { Benchmark.consume(copy.number(Self.picture3)) }
        }
    }
#endif
