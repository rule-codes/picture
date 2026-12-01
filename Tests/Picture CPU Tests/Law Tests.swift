import Testing

extension `Picture CPU Tests` {
    @Suite
    struct `The CPU renderer keeps, refuses and draws back as its laws say` {}
}

#if CPU
    import Numeric
    import Picture

    @testable import Picture_CPU

    extension `Picture CPU Tests`.`The CPU renderer keeps, refuses and draws back as its laws say` {
        typealias Tests = `Picture CPU Tests`

        @Test
        func `Reading cpu twice gives two renderers that keep nothing for each other`() throws {
            let count = `Picture CPU Tests`.`Building a picture draws nothing: a renderer draws each distinct source once, when it first needs it`.Count()
            let picture = `Picture CPU Tests`.`Building a picture draws nothing: a renderer draws each distinct source once, when it first needs it`.scene(count)
            var first = Tests.canvas(24, 20)
            try Picture.Renderer.cpu.render(picture, into: &first)
            var second = Tests.canvas(24, 20)
            try Picture.Renderer.cpu.render(picture, into: &second)
            #expect(first == second)
            // Two distinct sources, drawn afresh by each reading.
            #expect(count.value == 4)
        }

        @Test
        func `The store lets go of the rasters not asked for during a whole span`() throws {
            let count = `Picture CPU Tests`.`Building a picture draws nothing: a renderer draws each distinct source once, when it first needs it`.Count()
            func key(_ level: Float) throws -> Picture.Renderer.CPU.Cache.Key {
                let image = Picture.Image(
                    `Picture CPU Tests`.`Building a picture draws nothing: a renderer draws each distinct source once, when it first needs it`.Counted(level: level, count: count),
                    placement: Picture.Transform.identity
                )
                return Picture.Renderer.CPU.Cache.Key(try #require(Tests.source(of: image)))
            }
            let raster = Raster(width: 6, height: 5, repeating: Picture.Pixel.transparent)
            var store = Picture.Renderer.CPU.Cache(bound: 70)
            let (a, b, c) = (try key(0.1), try key(0.2), try key(0.3))
            store.keep(raster, for: a)
            store.keep(raster, for: b)
            #expect(store.raster(for: a) != nil)
            store.keep(raster, for: c)
            #expect(store.raster(for: a) != nil)
            store.keep(raster, for: try key(0.5))
            #expect(store.raster(for: b) == nil)
            #expect(store.raster(for: a) != nil && store.raster(for: c) != nil)
            // A raster larger than the bound is not kept at all.
            store.keep(Raster(width: 9, height: 9, repeating: Picture.Pixel.transparent), for: try key(0.4))
            #expect(store.raster(for: try key(0.4)) == nil)
            #expect(store.raster(for: a) != nil && store.raster(for: c) != nil)
        }

        @Test
        func `A sheet larger than the limit is refused as unsupported, and the raster is left as it was`() {
            // A zoom of amount −2000 reads points two thousand times as far out as they are from its centre.
            let content: Picture = [Tests.fill(Tests.rectangle(-20000, -20000, 40000, 40000), Tests.red)]
            let picture: Picture = [.layer(.init(content, effects: [.zoom(.init(center: Tests.at(4, 4), amount: -2000))]))]
            var raster = Tests.canvas(8, 8, Tests.pixel(0.1, 0.2, 0.3, 1))
            #expect(throws: Picture.Renderer.Error.unsupported) {
                try Picture.Renderer.cpu.render(picture, into: &raster)
            }
            #expect(raster == Tests.canvas(8, 8, Tests.pixel(0.1, 0.2, 0.3, 1)))
        }

        @Test
        func `Glass shows the hazed picture behind it, and its own tint is not hazed`() throws {
            let projection = try Projection<Double>.orthographic(width: 4, height: 4, near: 0, far: 20, depth: .unit)
            let square = try Mesh(
                vertices: [Point::Point<3, Double>([-3, -3, 0]), Point([3, -3, 0]), Point([3, 3, 0]), Point([-3, 3, 0])],
                faces: [Polygon(0, 1, 2, 3)]
            )
            let color = Picture.Color(red: 0.9, green: 0.4, blue: 0.1)
            let tint = Picture.Color(red: 0.2, green: 0.5, blue: 0.9, alpha: 0.4)
            let haze = Picture.Scene.Haze(Picture.Color(red: 0.6, green: 0.7, blue: 0.8), density: 0.1)
            let scene = Picture.Scene(
                camera: .init(projection: projection),
                viewport: .init(llx: 0, lly: 0, urx: 24, ury: 24),
                models: [
                    .init(square, transform: .translation(Vector([0, 0, -8])), material: .flat(color)),
                    .init(square, transform: .translation(Vector([0, 0, -3])), material: .glass(.init(.skin(bend: 0), tint: tint))),
                ],
                haze: haze
            )
            let raster = try Tests.drawn([.scene(scene)], on: Tests.canvas(24, 24))
            let behind = haze.pixel(color.pixel, at: 8)
            let expected = tint.pixel.composited(over: behind)
            #expect(Tests.close(Tests.at(raster, 12, 12), expected, within: 1e-5))
            #expect(!Tests.close(Tests.at(raster, 12, 12), haze.pixel(expected, at: 3), within: 1e-3))
        }
    }
#endif
