import Testing

extension `Picture CPU Tests` {
    @Suite
    struct `Wavelengths between the ends are placed only where the three traced paths agree` {}
}

#if CPU
    import Vector

    @testable import Picture
    @testable import Picture_CPU

    extension `Picture CPU Tests`.`Wavelengths between the ends are placed only where the three traced paths agree` {
        typealias Gather = Picture.Renderer.CPU.Gather

        static func gather(at place: (x: Double, y: Double), leaves: Int = 2, depth: Int = 2, weight: Double = 0.9, leaving direction: Vector<3, Double> = Vector([0, 0, -1])) -> Gather {
            var gather = Gather()
            gather.leaves = leaves
            gather.strongest = weight
            gather.place = place
            gather.main = .init(leaf: .init(origin: .zero, direction: direction, weight: weight, length: 1, depth: depth), share: 1, mirror: .transparent, coat: 1)
            return gather
        }

        @Test
        func `Paths that cross the same faces and leave alike agree`() {
            #expect(Picture.Renderer.CPU.Spectra.agreeing(Self.gather(at: (5, 0)), Self.gather(at: (0, 0)), Self.gather(at: (10, 0))))
        }

        @Test
        func `Paths with other leaves, other depths, other strengths, other exits or a read off the line do not`() {
            let short = Self.gather(at: (0, 0))
            let long = Self.gather(at: (10, 0))
            #expect(!Picture.Renderer.CPU.Spectra.agreeing(Self.gather(at: (5, 0), leaves: 3), short, long))
            #expect(!Picture.Renderer.CPU.Spectra.agreeing(Self.gather(at: (5, 0), depth: 4), short, long))
            #expect(!Picture.Renderer.CPU.Spectra.agreeing(Self.gather(at: (5, 0), weight: 0.5), short, long))
            #expect(!Picture.Renderer.CPU.Spectra.agreeing(Self.gather(at: (5, 0), leaving: Vector([0.3, 0, -1])), short, long))
            #expect(!Picture.Renderer.CPU.Spectra.agreeing(Self.gather(at: (5, 8)), short, long))
            #expect(!Picture.Renderer.CPU.Spectra.agreeing(Self.gather(at: (20, 0)), short, long))
        }

        @Test
        func `Ends that read one place agree with a read within half a pixel of it, and light without a direction agrees with none`() {
            func agree(_ x: Double, _ y: Double) -> Bool { Picture.Renderer.CPU.Spectra.agreeing(Self.gather(at: (x, y)), Self.gather(at: (4, 4)), Self.gather(at: (4, 4))) }
            #expect(agree(4, 4) && agree(4.25, 4.25) && agree(4, 4.5) && !agree(4, 4.75) && !agree(4.4, 4.4))
            #expect(!Picture.Renderer.CPU.Spectra.agreeing(Self.gather(at: (4, 4), leaving: .zero), Self.gather(at: (4, 4)), Self.gather(at: (4, 4))))
            #expect(Picture.Renderer.CPU.Spectra.cosine(.zero, Vector([0, 0, 1])) == 0)
        }

        @Test(arguments: [(0.0, 1), (0.25, 1), (0.26, 3), (1, 3), (1.5, 4), (29.5, 32), (30.5, 32), (1e19, 32), (.greatestFiniteMagnitude, 32), (.infinity, 32)])
        func `The wavelengths taken grow with the pixels the ends lie apart, up to the widest spectrum`(_ spread: Double, _ count: Int) {
            #expect(Picture.Renderer.CPU.Spectra.count(for: spread) == count)
        }

        @Test
        func `Light whose ends are read further apart than an integer counts is still weighed to one pixel`() {
            let indices = Picture.Renderer.CPU.Spectra.Indices(.init(index: 1.5, abbe: 30))
            var traced = 0
            let pixel = Picture.Renderer.CPU.Spectra.traced(indices, at: (0, 0)) { index in
                traced += 1
                var gather = Self.gather(at: (index.value * 1e100, 0), leaves: traced)
                gather.sum = SIMD4(1, 1, 1, 1)
                gather.total = 1
                return gather
            } placed: { _, _ in
                .transparent
            }
            #expect(traced == 3 + 32)
            #expect(abs(pixel.alpha - 1) < 1e-5 && abs(pixel.color.red - 1) < 1e-5 && abs(pixel.color.blue - 1) < 1e-5)
        }
    }
#endif
