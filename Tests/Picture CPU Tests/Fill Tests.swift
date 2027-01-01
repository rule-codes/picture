import Testing

extension `Picture CPU Tests` {
    @Suite
    struct `A renderer puts a fill's paint over what is behind by the share it covers` {}
}

#if CPU
    import Picture
    import Picture_CPU

    extension `Picture CPU Tests`.`A renderer puts a fill's paint over what is behind by the share it covers` {
        typealias Tests = `Picture CPU Tests`

        @Test
        func `Each pixel takes the paint over what was there, with the covered share of its square as coverage`() throws {
            let backdrop = Tests.blue.pixel
            let raster = try Tests.drawn([Tests.fill(Tests.rectangle(1, 0, 1.5, 2), Tests.translucent)], on: Tests.canvas(4, 2, backdrop))
            let paint = Tests.translucent.pixel
            for y: UInt in [0, 1] {
                #expect(Tests.at(raster, 0, y) == backdrop)
                #expect(Tests.at(raster, 1, y) == paint.composited(over: backdrop, coverage: 1))
                #expect(Tests.at(raster, 2, y) == paint.composited(over: backdrop, coverage: 0.5))
                #expect(Tests.at(raster, 3, y) == backdrop)
            }
        }

        @Test
        func `The fill covers what its rule calls inside`() throws {
            let outer = Tests.rectangle(0, 0, 3, 1)
            let inner = Tests.rectangle(1, 0, 1, 1)
            let both = Picture.Plane.Path(subpaths: outer.subpaths + inner.subpaths)
            let nonzero = try Tests.drawn([Tests.fill(both, Tests.red)], on: Tests.canvas(3, 1))
            let evenodd = try Tests.drawn([Tests.fill(both, Tests.red, rule: .evenodd)], on: Tests.canvas(3, 1))
            #expect(nonzero.pixels == [Tests.red.pixel, Tests.red.pixel, Tests.red.pixel])
            #expect(evenodd.pixels == [Tests.red.pixel, .transparent, Tests.red.pixel])
        }

        @Test
        func `A gradient drawn from stops made ready once is the gradient read stop by stop at every pixel`() throws {
            let gradients: [Picture.Gradient] = [
                .init([]),
                .init([.init(offset: 0.4, color: Tests.translucent)]),
                .init([.init(offset: 0, color: Tests.red), .init(offset: 0.3, color: Tests.blue), .init(offset: 1, color: Tests.translucent)]),
                .init([
                    .init(offset: 0.2, color: Tests.red), .init(offset: 0.5, color: Tests.blue), .init(offset: 0.5, color: Tests.translucent),
                    .init(offset: 0.35, color: .white), .init(offset: 0.8, color: Tests.red),
                ]),
                Picture.Gradient([.init(offset: 0, color: Tests.red), .init(offset: 1, color: Tests.blue)]).oklab(steps: 6),
            ]
            for gradient in gradients {
                let paints: [Picture.Paint] = [
                    .linear(.init(from: Tests.at(3, 1), to: Tests.at(31, 9), gradient)),
                    .linear(.init(from: Tests.at(5, 5), to: Tests.at(5, 5), gradient)),
                    .radial(.init(center: Tests.at(11, 6), radius: 14, gradient)),
                ]
                for paint in paints {
                    let drawn = try Tests.drawn([.shape(.init(Tests.rectangle(0, 0, 40, 12), fill: .init(paint)))], on: Tests.canvas(40, 12, Tests.blue.pixel))
                    let expected =
                        Tests.Canvas(width: 40, height: 12) { x, y in
                            paint.pixel(at: Tests.at(Double(Int(bitPattern: x)) + 0.5, Double(Int(bitPattern: y)) + 0.5)).composited(over: Tests.blue.pixel, coverage: 1)
                        } ?? .empty
                    #expect(drawn == expected)
                }
            }
        }

        @Test
        func `A paint is read at each pixel's centre in the shape's own space`() throws {
            let gradient = Picture.Gradient([.init(offset: 0, color: Tests.red), .init(offset: 1, color: Tests.translucent)])
            let linear = Picture.Paint.linear(.init(from: Tests.at(0, 0), to: Tests.at(4, 1), gradient))
            let radial = Picture.Paint.radial(.init(center: Tests.at(1, 1), radius: 3, gradient))
            let scale = Picture.Transform(rows: [[2, 0, 1], [0, 2, 0]])
            for paint in [linear, radial] {
                let shape = Picture.Element.shape(.init(Tests.rectangle(0, 0, 4, 2), fill: .init(paint)))
                let plain = try Tests.drawn([shape], on: Tests.canvas(4, 2))
                let scaled = try Tests.drawn([.group(.init([shape], transform: scale))], on: Tests.canvas(9, 4))
                for (x, y) in Tests.positions(4, 2) {
                    #expect(Tests.at(plain, x, y) == paint.pixel(at: Tests.at(Double(x) + 0.5, Double(y) + 0.5)))
                }
                for (x, y) in Tests.positions(9, 4) where x >= 1 {
                    let inner = Tests.at((Double(x) + 0.5 - 1) / 2, (Double(y) + 0.5) / 2)
                    #expect(Tests.close(Tests.at(scaled, x, y), paint.pixel(at: inner)))
                }
            }
        }

        @Test
        func `An image paint is the image's pixel at each centre`() throws {
            let image = Picture.Image(
                try Tests.Canvas(width: 2, height: 1, repeating: Tests.red.pixel).replacingFirst(with: Tests.translucent.pixel),
                placement: .init(rows: [[2, 0, 0], [0, 2, 0]])
            )
            let raster = try Tests.drawn([.shape(.init(Tests.rectangle(0, 0, 4, 2), fill: .init(.image(image))))], on: Tests.canvas(4, 2))
            for (x, y) in Tests.positions(4, 2) {
                #expect(Tests.at(raster, x, y) == image.pixel(at: Tests.at(Double(x) + 0.5, Double(y) + 0.5)))
            }
        }

        @Test(
            arguments: [(1, 1), (1, 97), (97, 1), (15, 17), (16, 16), (17, 33), (64, 64), (65, 129), (257, 131), (640, 360)] as [(UInt, UInt)]
        )
        func `A fill over the whole raster reaches every pixel, whatever its size`(width: UInt, height: UInt) throws {
            let paths = [
                Tests.rectangle(0, 0, Double(width), Double(height)),
                Tests.rectangle(-3, -2, Double(width) + 7, Double(height) + 5),
            ]
            for path in paths {
                let raster = try Tests.drawn([Tests.fill(path, Tests.red)], on: Tests.canvas(width, height, Tests.blue.pixel))
                #expect(raster.pixels.count == Int(width * height))
                #expect(raster.pixels.count { $0 != Tests.red.pixel } == 0)
            }
        }

        @Test
        func `What lies off the raster is not drawn, and a larger raster shows the same pixels`() throws {
            let picture: Picture = [
                Tests.fill(Tests.polygon([Tests.at(-3, -1), Tests.at(7.3, 0.4), Tests.at(2.2, 9.5)]), Tests.translucent),
                .group(.init([Tests.fill(Tests.rectangle(-2, -2, 20, 20), Tests.red)], clip: .init(Tests.rectangle(1.5, 0.25, 2, 2.5)))),
                .layer(.init([Tests.fill(Tests.rectangle(2.5, 1.5, 3, 3), Tests.blue)], opacity: 0.5, blend: .multiply)),
            ]
            let small = try Tests.drawn(picture, on: Tests.canvas(5, 3))
            let large = try Tests.drawn(picture, on: Tests.canvas(12, 11))
            let window = try large.cropped(to: .init(x: .zero, y: .zero, width: 5, height: 3))
            #expect(Tests.close(small, window))
        }
    }

    extension Raster<Picture.Pixel> {
        func replacingFirst(with pixel: Picture.Pixel) throws -> Self {
            var copy = self
            try copy.replace(x: .zero, y: .zero, with: pixel)
            return copy
        }
    }

    extension `Picture CPU Tests` {
        @Suite
        struct `A picture draws where its parts are at their edges` {}
    }

    extension `Picture CPU Tests`.`A picture draws where its parts are at their edges` {
        typealias Tests = `Picture CPU Tests`

        @Test
        func `A radial gradient without a radius paints its first colour`() throws {
            let paint = Picture.Paint.radial(.init(center: Tests.at(2, 2), radius: 0, .init([.init(offset: 0, color: Tests.red), .init(offset: 1, color: Tests.blue)])))
            let raster = try Tests.drawn([.fill(Tests.rectangle(0, 0, 4, 4), paint)], on: Tests.canvas(4, 4))
            #expect(raster.pixels.allSatisfy { $0 == Tests.red.pixel })
        }

        @Test
        func `A clipped group in a layer with an effect draws as the effect of what the clip leaves`() throws {
            let clip = Picture.Clip(Tests.rectangle(2, 2, 6, 6))
            let effects: [Picture.Effect] = [.blur(.init(deviation: 1))]
            let clipped = try Tests.drawn([.layer(.init([.group(.init([Tests.fill(Tests.rectangle(0, 0, 16, 16), Tests.red)], clip: clip))], effects: effects))], on: Tests.canvas(16, 16))
            let cut = try Tests.drawn([.layer(.init([Tests.fill(Tests.rectangle(2, 2, 6, 6), Tests.red)], effects: effects))], on: Tests.canvas(16, 16))
            #expect(Tests.close(clipped, cut))
        }

        @Test
        func `Glass out of sight beside glass in sight changes nothing`() throws {
            let slab = try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.slab(.init(.body(.init(index: 1.5))), distance: 2)
            var away = slab
            away.transform = `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.translation(0, 0, 500)
            let one = try Tests.drawn(
                Picture(
                    `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.halves + [
                        .scene(try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.flat([slab]))
                    ]
                ),
                on: Tests.canvas(40, 40)
            )
            let both = try Tests.drawn(
                Picture(
                    `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.halves + [
                        .scene(try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.flat([slab, away]))
                    ]
                ),
                on: Tests.canvas(40, 40)
            )
            #expect(Tests.close(one, both))
        }

        @Test
        func `Glass behind something opaque is hidden by it, its shadow too`() throws {
            let side = 0.8
            let front = try Mesh(
                vertices: [
                    `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.Vertex([-side, -side, -2]),
                    `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.Vertex([side, -side, -2]),
                    `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.Vertex([side, side, -2]),
                    `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.Vertex([-side, side, -2]),
                ],
                faces: [Polygon(0, 1, 2, 3)]
            )
            let shadow = Picture.Glass.Shadow(color: .init(red: 0, green: 0, blue: 0, alpha: 0.5), softness: 1, offset: Vector([0, 0]))
            let scene = try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.flat(
                [.init(front, material: .flat(Tests.red)), try `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.slab(.init(.body(.init(index: 1.5))))],
                shadows: [shadow]
            )
            let raster = try Tests.drawn([Tests.fill(Tests.rectangle(0, 0, 40, 40), .white), .scene(scene)], on: Tests.canvas(40, 40))
            #expect(Tests.close(Tests.at(raster, 20, 20), Tests.red.pixel, within: 1e-3))
            #expect(!Tests.close(Tests.at(raster, 8, 20), Tests.red.pixel, within: 0.1))
        }

        @Test
        func `A pane that is a skin is drawn by its bend, over what is behind it`() throws {
            let region = Picture.Plane.Region.rectangle(.init(llx: 5, lly: 5, urx: 35, ury: 35), radius: 4)
            let raster = try Tests.drawn(
                Picture(
                    `Picture CPU Tests`.`A renderer draws glass with a body by the way light takes through it`.halves + [.pane(.init(region, glass: .init(.skin(bend: 6)), thickness: 6, boundary: 8))]
                ),
                on: Tests.canvas(40, 40)
            )
            #expect(Tests.close(Tests.at(raster, 14, 20), Tests.red.pixel, within: 1e-3))
            #expect(Tests.close(Tests.at(raster, 26, 20), Tests.blue.pixel, within: 1e-3))
        }

        @Test
        func `Grain too far out to have a cell changes nothing`() throws {
            let fill: Picture = [Tests.fill(Tests.rectangle(0, 0, 4, 4), Picture.Color(gray: 0.5))]
            let grain = Picture.Effect.grain(.init(seed: .init(seed: 1), amount: 0.5, size: 1e-300))
            let plain = try Tests.drawn(fill, on: Tests.canvas(4, 4))
            #expect(Tests.close(try Tests.drawn([.layer(.init(fill, effects: [grain]))], on: Tests.canvas(4, 4)), plain))
        }
    }
#endif
