import Testing

#if Metal && canImport(Metal)
    import Picture
    import Picture_CPU
    @testable import Picture_Metal

    extension `Metal Tests` {
        /// A layer that keeps only what is behind it inside a soft-edged image, as a vignette's mask does.
        static var veil: Picture.Element {
            let soft = Picture.Layer([fill(rectangle(6, 5, 27, 29), .white)], effects: [.blur(.init(deviation: 2.5))])
            let rectangle = Picture.Plane.Rectangle(llx: .quantized(-10), lly: .quantized(-10), urx: .quantized(50), ury: .quantized(50))
            return .layer(Picture.Layer([.image(Picture([.layer(soft)]), in: rectangle, scale: 1)], operator: .destinationIn))
        }

        static func grain(_ seed: UInt64, amount: Double = 0.25, size: Double = 1.2) -> Picture.Effect {
            .grain(.init(seed: .init(seed, 7), amount: amount, size: size))
        }

        /// Layers whose composite takes over a mask, grains or both, by name, with whether it takes the mask and
        /// how many grains.
        static var folding: [(name: String, layer: Picture.Layer, veil: Bool, grains: Int)] {
            let veiled = Picture(content.elements + [veil])
            return [
                ("a mask on a multiplied layer", Picture.Layer(veiled, blend: .multiply), true, 0),
                ("a mask on a layer at part opacity", Picture.Layer(veiled, opacity: 0.6), true, 0),
                ("a mask and a grain", Picture.Layer(veiled, effects: [grain(1)], blend: .multiply), true, 1),
                ("a mask, a blur far narrower than a pixel and a grain", Picture.Layer(veiled, effects: [.blur(.init(deviation: 0.05)), grain(2)]), true, 1),
                ("a mask under a blur, and a grain", Picture.Layer(veiled, effects: [.blur(.init(deviation: 1.5)), grain(3)]), false, 1),
                ("three grains", Picture.Layer(content, effects: [grain(4, amount: 0.04, size: 1.3), grain(5, amount: 0.03, size: 4.5), grain(6, amount: 0.02, size: 17)]), false, 3),
                ("a blur and two grains", Picture.Layer(content, effects: [.blur(.init(deviation: 1)), grain(7), grain(8, size: 3)], opacity: 0.8), false, 2),
                ("a mask alone", Picture.Layer([veil]), true, 0),
            ]
        }

        /// A picture drawn on 40 × 40 over cream through a renderer.
        static func raster(_ picture: Picture, through renderer: Picture.Renderer) throws(Picture.Renderer.Error) -> Raster<Picture.Pixel> {
            var raster = Raster<Picture.Pixel>(width: 40, height: 40, repeating: cream.pixel)
            try renderer.render(picture, into: &raster)
            return raster
        }

        @Test
        func `A composite takes over the mask a layer ends on and the grains its effects end on`() throws {
            let halved = Picture.Transform(rows: [[0.5, 0, 3], [0, 0.5, 2]])
            for (name, layer, veil, grains) in Self.folding {
                for transform in [Picture.Transform.identity, halved] {
                    let fold = try Picture.Renderer.Metal.Drawing.fold(layer, under: transform)
                    #expect((fold?.veil != nil) == veil, "\(name)")
                    #expect(fold?.grains.count == grains, "\(name)")
                }
            }
            let five = Picture.Layer(Self.content, effects: (0..<5).map { Self.grain($0) })
            #expect(try Picture.Renderer.Metal.Drawing.fold(five, under: .identity) == nil)
            #expect(try Picture.Renderer.Metal.Drawing.fold(Picture.Layer(Self.content, effects: [.blur(.init(deviation: 1))]), under: .identity) == nil)
        }

        @Test
        func `A layer put down by a folding composite is the layer the CPU puts down`() throws {
            guard let folding = Picture.Renderer.metal else { return }
            let moved = Picture.Transform(rows: [[0.5, 0, 3.3], [0, 0.5, 2.6]])
            for (name, layer, _, grains) in Self.folding where grains == 0 {
                for picture in [Picture(Self.backdrop + [.layer(layer)]), Picture(Self.backdrop + [.group(.init([.layer(layer)], transform: moved))])] {
                    let folded = try Self.raster(picture, through: folding)
                    let agreement = Self.agree(try Self.raster(picture, through: .cpu), folded)
                    #expect(agreement.agree, "\(name): \(agreement.worst) levels apart, \(agreement.beyond) beyond one")
                }
            }
        }

        /// A painting as a watercolour sheet lays it out: an image of paper, then passes under one transform, each a
        /// layer ending on a mask, some multiplied, blurred or grained, all under grains of the whole.
        static func painting(operator: W3C.Compositing.Operator = .sourceOver, opacity: Float = 1, grained: Bool = true) -> Picture.Layer {
            let rectangle = Picture.Plane.Rectangle(llx: .quantized(0), lly: .quantized(0), urx: .quantized(40), ury: .quantized(40))
            let paper = Picture.Element.image(Picture([fill(self.rectangle(0, 0, 40, 40), cream), fill(self.rectangle(0, 20, 40, 1), .white)]), in: rectangle, scale: 1)
            let lines: Picture = [fill(self.rectangle(4, 6, 30, 1.5), red), fill(self.rectangle(9, 3, 1.2, 33), Picture.Color(red: 0.1, green: 0.1, blue: 0.2))]
            let passes: [Picture.Element] = [
                .layer(Picture.Layer(Picture(content.elements + [veil]), blend: .multiply)),
                .layer(Picture.Layer([veil], opacity: 0.8)),
                .layer(Picture.Layer([fill(triangle, Picture.Color(red: 0.2, green: 0.5, blue: 0.3, alpha: 0.6)), veil], blend: .multiply)),
                .layer(Picture.Layer([fill(self.rectangle(20, 22, 9, 9), .white)], effects: [.blur(.init(deviation: 0.7))], opacity: 0.9)),
                .layer(Picture.Layer(Picture(lines.elements + [veil]), effects: [.blur(.init(deviation: 0.55))], opacity: 0.75, blend: .multiply)),
                .layer(Picture.Layer(Picture(lines.elements + [veil]), effects: [.blur(.init(deviation: 0.05))] + (grained ? [grain(11)] : []), blend: .multiply)),
            ]
            let placed = Picture.Transform(rows: [[1.1, 0, -2.3], [0, 1.1, -1.7]])
            return Picture.Layer(
                [paper, .group(.init(Picture(passes), transform: placed))],
                effects: grained ? [grain(4, amount: 0.04, size: 1.3), grain(5, amount: 0.03, size: 4.5), grain(6, amount: 0.02, size: 17)] : [],
                opacity: opacity,
                operator: `operator`
            )
        }

        @Test
        func `A resolve takes a painting's paper and passes as its parts`() throws {
            let state = Picture.Renderer.CPU.State(transform: .identity, mask: nil)
            let box = Picture.Renderer.CPU.Box(left: 0, top: 0, right: 40, bottom: 40)
            var parts: [Picture.Renderer.Metal.Drawing.Part] = []
            #expect(try Picture.Renderer.Metal.Drawing.parts(Self.painting().content, state, in: box, into: &parts))
            #expect(parts.count == 7)
            var plain: [Picture.Renderer.Metal.Drawing.Part] = []
            #expect(try !Picture.Renderer.Metal.Drawing.parts(Self.content, state, in: box, into: &plain))
        }

        @Test
        func `A painting put down by one resolve is the painting the CPU puts down, but for its grains`() throws {
            guard let folding = Picture.Renderer.metal else { return }
            let halved = Picture.Transform(rows: [[0.5, 0, 3.3], [0, 0.5, 2.6]])
            let clip = Picture.Clip(Self.triangle)
            let pictures: [(name: String, picture: Picture)] = [
                ("as it stands", [.layer(Self.painting(grained: false))]),
                ("over a backdrop at part opacity", Picture(Self.backdrop + [.layer(Self.painting(opacity: 0.7, grained: false))])),
                ("made smaller", Picture(Self.backdrop + [.group(.init([.layer(Self.painting(grained: false))], transform: halved))])),
                ("copied over what is behind", Picture(Self.backdrop + [.group(.init([.layer(Self.painting(operator: .copy, grained: false))], transform: halved))])),
                ("inside a clip", Picture(Self.backdrop + [.group(.init([.layer(Self.painting(grained: false))], clip: clip))])),
            ]
            for (name, picture) in pictures {
                let agreement = Self.agree(try Self.raster(picture, through: .cpu), try Self.raster(picture, through: folding))
                #expect(agreement.agree, "\(name): \(agreement.worst) levels apart, \(agreement.beyond) beyond one")
            }
        }
    }
#endif
