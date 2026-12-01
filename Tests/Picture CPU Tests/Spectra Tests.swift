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
    }
#endif
