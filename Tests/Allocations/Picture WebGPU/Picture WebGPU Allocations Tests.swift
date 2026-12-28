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

        @Test
        func `Picture.Renderer.WebGPU.Context.words makes no allocation`() {
            var context = Picture.Renderer.WebGPU.Context()
            Self.record("Picture.Renderer.WebGPU.Context.words", expected: 0) { Benchmark.consume(context?.words) }
        }

        @Test
        func `Picture.Renderer.WebGPU.Context.kernels makes no allocation`() {
            var context = Picture.Renderer.WebGPU.Context()
            Self.record("Picture.Renderer.WebGPU.Context.kernels", expected: 0) { Benchmark.consume(context?.kernels) }
        }

        @Test
        func `Picture.Renderer.WebGPU.Context.present(_:width:height:over:) allocates 15`() {
            var context = Picture.Renderer.WebGPU.Context()
            // CEILING: The plan of the frame and the tables that hold its canvas and its waiting pass.
            Self.record("Picture.Renderer.WebGPU.Context.present(_:width:height:over:)", expected: 15) { do { try context?.present(.empty, width: 1, height: 1, over: .transparent) } catch {} }
        }

        @Test
        func `Picture.Renderer.WebGPU.Context.draw(_:width:height:over:) allocates 15`() {
            var context = Picture.Renderer.WebGPU.Context()
            // CEILING: The plan of the frame and the tables that hold its canvas and its waiting pass.
            Self.record("Picture.Renderer.WebGPU.Context.draw(_:width:height:over:)", expected: 15) { do { try context?.draw(.empty, width: 1, height: 1, over: .transparent) } catch {} }
        }

        @Test
        func `Picture.Renderer.WebGPU.Context.show() makes no allocation`() {
            var context = Picture.Renderer.WebGPU.Context()
            Self.record("Picture.Renderer.WebGPU.Context.show()", expected: 0) { Benchmark.consume(context?.show()) }
        }

        @Test
        func `Picture.Renderer.WebGPU.Context.render(_:width:height:over:landed:) allocates 19`() {
            var context = Picture.Renderer.WebGPU.Context()
            // CEILING: The plan of the frame, the tables that hold its canvas and the read back.
            Self.record("Picture.Renderer.WebGPU.Context.render(_:width:height:over:landed:)", expected: 19) {
                do { try context?.render(.empty, width: 1, height: 1, over: .transparent, landed: { _ in }) } catch {}
            }
        }

        @Test
        func `Picture.Renderer.WebGPU.Context.encode(_:width:height:over:landed:) allocates 24`() {
            var context = Picture.Renderer.WebGPU.Context()
            // CEILING: The plan of the frame, the tables that hold its canvas, the encoded target and the read back.
            Self.record("Picture.Renderer.WebGPU.Context.encode(_:width:height:over:landed:)", expected: 24) {
                do { try context?.encode(.empty, width: 1, height: 1, over: .transparent, landed: { _ in }) } catch {}
            }
        }
    }
#endif
