#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Byte
    import Picture
    import Picture_PNG
    import Raster
    import Testing
    import W3C_PNG

    extension Allocations {
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pngInput1: Cardinal = 1
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pngInput2: W3C.PNG.ColorType = W3C.PNG.ColorType.grayscale
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pngInput3: Byte = Byte(bitPattern: 1)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pngInput4: [Byte] = [Self.pngInput3]
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pngInput5: W3C.PNG.Image = try! W3C.PNG.Image(
            width: Self.pngInput1,
            height: Self.pngInput1,
            colorType: Self.pngInput2,
            bitDepth: Self.pngInput1,
            rawPixels: Self.pngInput4
        )
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pngInput6: W3C.Compositing.Premultiplied<Swift.Float> = W3C.Compositing.Premultiplied<Float>.transparent
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pngInput7: Picture.Pixel = Self.pngInput6
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let pngInput8: Raster<Picture.Pixel> = Raster<Picture.Pixel>(width: Self.pngInput1, height: Self.pngInput1, repeating: Self.pngInput7)

        @Test
        func `Raster.init(_:) allocates 2`() {
            // CEILING: The raster's pixels, and the table of the linear value of each sample level: two allocations.
            Self.record("Raster.init(_:)", expected: 2) { do { Benchmark.consume(try Raster<Picture.Pixel>(Self.pngInput5)) } catch {} }
        }

        @Test
        func `W3C.PNG.Image.init(_:) allocates 1`() {
            // CEILING: The image's own bytes: one allocation.
            Self.record("W3C.PNG.Image.init(_:)", expected: 1) { do { Benchmark.consume(try W3C.PNG.Image(Self.pngInput8)) } catch {} }
        }
    }
#endif
