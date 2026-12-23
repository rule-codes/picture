#if (os(macOS) || os(Linux)) && !DEBUG
    import Angle
    import Benchmark
    import Bottosson_Oklab
    import Cardinal
    import Color
    import Direction
    import Geometry
    import IEC_61966_2_1_Pixel
    import Interface
    import Matrix
    import Mesh
    import Noise
    import Numeric
    import Picture
    import Pixel
    import Point
    import Projection
    import Raster
    import Raster_Pixel
    import Refraction
    import Renderer
    import Standard_Library_Extensions
    import Studio
    import Testing
    import Threefry
    import Typesetting
    import Vector
    import W3C_Compositing

    extension Allocations {
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let bytes: Raster<Pixel::Pixel.BGRA> = Raster<Pixel::Pixel.BGRA>(
            width: 1,
            height: 1,
            repeating: Pixel::Pixel.BGRA(linear: Self.picture1, green: Self.picture1, blue: Self.picture1, alpha: Self.picture1)
        )
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let picture1: Swift.Float = 1.5
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let picture2: Picture.Color = Picture.Color.black
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let picture3: Swift.Double = 1.5
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let picture8: Picture = Picture.empty
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let picture12: Picture.Glow = Picture.Glow(deviation: Self.picture3, strength: Self.picture3)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let picture13: Picture.Gradient.Stop = Picture.Gradient.Stop(offset: Self.picture1, color: Self.picture2)
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let picture14: [Picture.Gradient.Stop] = [Self.picture13]
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let picture18: [Picture.Color] = [Self.picture2]
        // SAFETY: set once at first use and never mutated.
        nonisolated(unsafe) static let picture19: Cardinal = 1

        @Test
        func `Picture.Glow.applied(to:sparing:) allocates 3`() {
            Self.record("Picture.Glow.applied(to:sparing:)", expected: 3) { Benchmark.consume(Self.picture12.applied(to: Self.picture8)) }
        }

        @Test
        func `Picture.Glow.applied(to:strength:sparing:) allocates 3`() {
            Self.record("Picture.Glow.applied(to:strength:sparing:)", expected: 3) { Benchmark.consume(Self.picture12.applied(to: Self.picture8, strength: Self.picture3)) }
        }

        @Test
        func `Picture.Gradient.falloff(_:core:stops:) allocates 4`() {
            Self.record("Picture.Gradient.falloff(_:core:stops:)", expected: 4) { Benchmark.consume(Picture.Gradient.falloff(Self.picture2)) }
        }

        @Test
        func `Picture.Gradient.init(_:) allocates 3`() {
            Self.record("Picture.Gradient.init(_:)", expected: 3) { Benchmark.consume(Picture.Gradient(Self.picture14)) }
        }

        @Test
        func `Picture.Gradient.init(evenly:) allocates 4`() {
            Self.record("Picture.Gradient.init(evenly:)", expected: 4) { Benchmark.consume(Picture.Gradient(evenly: Self.picture18)) }
        }

        @Test
        func `Picture.Renderer.init(render:) allocates 1`() {
            Self.record("Picture.Renderer.init(render:)", expected: 1) { Benchmark.consume(Picture.Renderer(render: { _, _ in })) }
        }

        @Test
        func `Picture.exposure(samples:_:) allocates 1`() {
            Self.record("Picture.exposure(samples:_:)", expected: 1) { Benchmark.consume(Picture.exposure(samples: Self.picture19) { _ in Self.picture8 }) }
        }

        @Test
        func `Picture.glow(deviation:strength:sparing:) allocates 3`() {
            Self.record("Picture.glow(deviation:strength:sparing:)", expected: 3) { Benchmark.consume(Self.picture8.glow(deviation: Self.picture3)) }
        }

        @Test
        func `Raster.init(_:) allocates 1`() {
            Self.record("Raster.init(_:)", expected: 1) { Benchmark.consume(Raster<Picture.Pixel>(Self.bytes)) }
        }
    }
#endif
