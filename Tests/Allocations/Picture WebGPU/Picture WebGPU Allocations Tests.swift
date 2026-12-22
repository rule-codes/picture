#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Picture
    import Picture_WebGPU
    import Testing

    extension Allocations {
        @Test
        func `Picture.Renderer.WebGPU.Context.init(words:) allocates 1`() {
            Self.record("Picture.Renderer.WebGPU.Context.init(words:)", expected: 1) { Benchmark.consume(Picture.Renderer.WebGPU.Context()) }
        }
    }
#endif
