import Testing

#if Metal && canImport(Metal)
    import Picture
    import Picture_CPU
    import Picture_Metal
    import Picture_Test_Support

    extension `Metal Tests` {
        /// A part of the content kept as an image at `scale` pixels to a unit, shown under a transform.
        static func kept(scale: Double, under transform: Picture.Transform) -> Picture.Element { Picture.Sample.kept(scale: scale, under: transform) }

        /// Pictures that show a kept part.
        static var shown: [(name: String, picture: Picture)] { Picture.Sample.shown }

        @Test
        func `The GPU draws a kept part of a picture itself and reads it where it is shown, within its tolerance of the CPU`() throws {
            for (name, picture) in Self.shown {
                guard let drawn = try Self.drawn(picture) else { return }
                #expect(drawn.fallbacks.isEmpty, "\(name)")
                let agreement = Self.agree(drawn.cpu, drawn.metal)
                #expect(agreement.agree, "\(name): \(agreement.worst) levels apart, \(agreement.beyond) beyond one")
            }
        }

        @Test
        func `A renderer that has kept a part draws every picture that shows it as a fresh renderer does`() async throws {
            guard let keeping = Picture.Renderer.Metal.Owner() else { return }
            for _ in 0..<2 {
                for (name, picture) in Self.shown {
                    guard let fresh = Picture.Renderer.metal(fallback: { _ in }) else { return }
                    var plain = Raster<Picture.Pixel>(width: 40, height: 40, repeating: Self.cream.pixel)
                    try fresh.render(picture, into: &plain)
                    let again = try await keeping.rendered(picture, over: Raster<Picture.Pixel>(width: 40, height: 40, repeating: Self.cream.pixel))
                    #expect(again.pixels == plain.pixels, "\(name)")
                }
            }
        }
    }
#endif

#if Metal && canImport(Metal)
    @testable import Picture_Metal

    extension Picture.Renderer.Metal.Owner {
        /// How many sheets of kept parts commands are counted as using, and how many sets of commands are in flight.
        func counted() -> (used: Int, flights: Int) {
            (context.stores.images.held.values.count { $0.uses > 0 }, context.stores.flights.count)
        }
    }

    extension `Metal Tests` {
        @Test
        func `A picture whose task is cancelled leaves nothing in flight and no kept part counted as read`() async throws {
            guard let owner = Picture.Renderer.Metal.Owner() else { return }
            let ground = Raster<Picture.Pixel>(width: 40, height: 40, repeating: Self.cream.pixel)
            // Each picture is cancelled at once: before its turn, while it is sent, or while the GPU draws it.
            let drawings = (Self.shown + Self.shown).map { _, picture in Task { try await owner.rendered(picture, over: ground) } }
            for drawing in drawings { drawing.cancel() }
            for drawing in drawings { _ = await drawing.result }
            let counted = await owner.counted()
            #expect(counted.used == 0)
            #expect(counted.flights == 0)
        }
    }
#endif
