#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Cardinal
    import Picture
    import Picture_CPU
    import Picture_Drawing
    import Testing

    extension Allocations {
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pixels: Cardinal = 1

        @Test
        func `Picture.Drawing.cpu allocates 3`() {
            Self.record("Picture.Drawing.cpu", expected: 3) { Benchmark.consume(Picture.Drawing.cpu) }
        }

        @Test
        func `Picture.Drawing.cpu(keeping:) allocates 3`() {
            Self.record("Picture.Drawing.cpu(keeping:)", expected: 3) { Benchmark.consume(Picture.Drawing.cpu(keeping: Self.pixels)) }
        }

        @Test
        func `Picture.Renderer.cpu allocates 2`() {
            Self.record("Picture.Renderer.cpu", expected: 2) { Benchmark.consume(Picture.Renderer.cpu) }
        }

        @Test
        func `Picture.Renderer.cpu(keeping:) allocates 2`() {
            Self.record("Picture.Renderer.cpu(keeping:)", expected: 2) { Benchmark.consume(Picture.Renderer.cpu(keeping: Self.pixels)) }
        }

        @Test
        func `Picture.Renderer.liveValue allocates 2`() {
            Self.record("Picture.Renderer.liveValue", expected: 2) { Benchmark.consume(Picture.Renderer.liveValue) }
        }
    }
#endif
