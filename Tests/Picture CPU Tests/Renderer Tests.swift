import Testing

extension `Picture CPU Tests` {
    @Suite
    struct `The CPU renderer draws a picture over what is there, the same way each time` {}
}

#if CPU
    import Picture
    import Picture_CPU

    extension `Picture CPU Tests`.`The CPU renderer draws a picture over what is there, the same way each time` {
        typealias Tests = `Picture CPU Tests`

        static let picture: Picture = [
            Tests.fill(Tests.polygon([Tests.at(0.3, 0.2), Tests.at(3.6, 1.1), Tests.at(1.2, 2.8)]), Tests.translucent),
            .group(.init([Tests.fill(Tests.rectangle(0, 0, 4, 3), Tests.red)], clip: .init(Tests.rectangle(2.5, 0.5, 1, 2)))),
        ]

        static let backdrop = Tests.canvas(4, 3, Tests.blue.pixel)

        @Test
        func `A renderer draws over what is already there, and changes nothing when it fails`() throws {
            let refused = Picture.Element.shape(
                .init(Tests.rectangle(0, 0, 1, 1), stroke: .init(.solid(.black), pen: .init(width: -1, join: .round, cap: .round)))
            )
            var raster = Self.backdrop
            #expect(throws: Picture.Renderer.Error.path(.width)) { try Tests.renderer.render(Self.picture.appending([refused]), into: &raster) }
            #expect(raster == Self.backdrop)
            var inside = Self.backdrop
            #expect(throws: Picture.Renderer.Error.path(.width)) {
                try Tests.renderer.render(Self.picture.appending([.layer(.init([.group(.init([refused]))]))]), into: &inside)
            }
            #expect(inside == Self.backdrop)
        }

        @Test
        func `A raster wider or higher than a box reaches is refused and left as it was`() throws {
            let reach = UInt(Picture.Renderer.CPU.Box.reach)
            for (width, height) in [(reach + 1, 0), (0, reach + 1)] as [(UInt, UInt)] {
                var raster = Tests.canvas(width, height)
                #expect(throws: Picture.Renderer.Error.unsupported) { try Tests.renderer.render(Self.picture, into: &raster) }
                #expect(raster.width == Cardinal(width) && raster.height == Cardinal(height))
            }
            var widest = Tests.canvas(reach, 0)
            try Tests.renderer.render(Self.picture, into: &widest)
            #expect(widest == Tests.canvas(reach, 0))
        }

        @Test
        func `The same renderer on the same machine gives equal rasters for equal pictures`() throws {
            let renderer = Picture.Renderer.cpu
            let equal = Picture(Self.picture.elements.map { $0 })
            #expect(equal == Self.picture)
            var first = Self.backdrop
            try renderer.render(Self.picture, into: &first)
            var second = Self.backdrop
            try renderer.render(equal, into: &second)
            #expect(first == second)
            #expect(first != Self.backdrop)
        }
    }
#endif
