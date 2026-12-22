#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Dependency
    import Picture
    import Picture_Drawing
    import Testing

    extension Allocations {
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let renderer: Picture.Renderer = Picture.Renderer(render: { _, _ in })
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let making: Picture.Making = Picture.Making { _ in Picture.empty }

        @Test
        func `Picture.Drawing.init(_:) allocates 3`() {
            Self.record("Picture.Drawing.init(_:)", expected: 3) { Benchmark.consume(Picture.Drawing(Self.renderer)) }
        }

        @Test
        func `Picture.Making.binding(_:) allocates 1`() {
            Self.record("Picture.Making.binding(_:)", expected: 1) { Benchmark.consume(Self.making.binding { _ in }) }
        }
    }
#endif
