#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Picture
    import Picture_Drawing
    import Testing

    extension Allocations {
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let renderer: Picture.Renderer = Picture.Renderer(render: { _, _ in })

        @Test
        func `Picture.Drawing.init(_:) allocates 3`() {
            Self.record("Picture.Drawing.init(_:)", expected: 3) { Benchmark.consume(Picture.Drawing(Self.renderer)) }
        }
    }
#endif
