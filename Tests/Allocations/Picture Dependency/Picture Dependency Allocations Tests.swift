#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Picture
    import Picture_Dependency
    import Testing

    extension Allocations {
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let making: Picture.Making = Picture.Making { _ in Picture.empty }

        @Test
        func `Picture.Making.binding(_:) allocates 1`() {
            Self.record("Picture.Making.binding(_:)", expected: 1) { Benchmark.consume(Self.making.binding { _ in }) }
        }
    }
#endif
