import Testing

extension `Picture CPU Tests` {
    @Suite
    struct `A renderer draws a pane through its glass` {}
}

#if CPU
    import Numeric
    import Picture
    import Picture_CPU

    extension `Picture CPU Tests`.`A renderer draws a pane through its glass` {
        typealias Tests = `Picture CPU Tests`

        static let region = Picture.Plane.Region.rectangle(.init(llx: 10, lly: 10, urx: 70, ury: 50), radius: 12)

        static func pane(_ glass: Picture.Glass, distance: Double = 1, shadow: Picture.Glass.Shadow? = nil) -> Picture.Element {
            .pane(Picture.Glass.Pane(region, glass: glass, thickness: 8, boundary: 10, distance: distance, shadows: shadow.map { [$0] } ?? []))
        }

        static let stripes: [Picture.Element] =
            [Tests.fill(Tests.rectangle(0, 0, 80, 60), .black)]
            + stride(from: 0.0, to: 80, by: 8).map { Tests.fill(Tests.rectangle($0, 0, 4, 60), .white) }

        @Test
        func `A pane over a flat colour gives that colour under its tint, less what its faces mirror, in its level middle`() throws {
            let colour = Picture.Color(red: 0.2, green: 0.6, blue: 0.9)
            let tint = Picture.Color(red: 1, green: 1, blue: 1, alpha: 0.25)
            let glass = Picture.Glass(.body(.init(index: 1.6, abbe: 20)), tint: tint, frost: 6)
            let raster = try Tests.drawn([Tests.fill(Tests.rectangle(-100, -100, 300, 300), colour), Self.pane(glass, distance: 5)], on: Tests.canvas(80, 60))
            let r = Float(Refraction.Interface<Double>(from: .vacuum, into: 1.6).reflectance(cosine: 1))
            let through = Tests.passed(tint.pixel.composited(over: colour.pixel), index: 1.6)
            let back = tint.pixel.composited(over: Picture.Color.black.pixel)
            let expected = Tests.pixel(through.color.red + (1 - r) * r * back.color.red, through.color.green + (1 - r) * r * back.color.green, through.color.blue + (1 - r) * r * back.color.blue, 1)
            for (x, y) in Tests.positions(80, 60) {
                let distance = Self.region.distance(to: Tests.at(Double(x) + 0.5, Double(y) + 0.5))
                if distance < -12 { #expect(Tests.close(Tests.at(raster, x, y), expected, within: 2e-4)) }
                if distance < -1 { #expect(abs(Tests.at(raster, x, y).alpha - 1) < 1e-5) }
                if distance > 1 { #expect(Tests.at(raster, x, y) == colour.pixel) }
            }
        }

        @Test
        func `A clear pane of index one shows the picture as it is, and leaves the outside alone`() throws {
            let plain = try Tests.drawn(Picture(Self.stripes), on: Tests.canvas(80, 60))
            let through = try Tests.drawn(Picture(Self.stripes + [Self.pane(Picture.Glass(.body(.init(index: 1))))]), on: Tests.canvas(80, 60))
            for (x, y) in Tests.positions(80, 60) {
                let distance = Self.region.distance(to: Tests.at(Double(x) + 0.5, Double(y) + 0.5))
                guard distance > 1.5 || distance < -5.5 else { continue }
                #expect(Tests.close(Tests.at(through, x, y), Tests.at(plain, x, y), within: 1e-5))
            }
        }

        @Test
        func `The rim lenses the picture while the level middle shows it in place`() throws {
            let plain = try Tests.drawn(Picture(Self.stripes), on: Tests.canvas(80, 60))
            let through = try Tests.drawn(Picture(Self.stripes + [Self.pane(Picture.Glass(.body(.init(index: 1.5))), distance: 10)]), on: Tests.canvas(80, 60))
            for x in (UInt(30)..<50) { #expect(Tests.close(Tests.at(through, x, 30), Tests.passed(Tests.at(plain, x, 30)), within: 1e-5)) }
            let changed = (UInt(11)..<18).contains { x in !Tests.close(Tests.at(through, x, 30), Tests.at(plain, x, 30), within: 1e-2) }
            #expect(changed)
        }

        @Test
        func `A shadow darkens around the pane and the pane shows the picture without it`() throws {
            let white = Picture.Color.white
            let shadow = Picture.Glass.Shadow(color: Picture.Color(red: 0, green: 0, blue: 0, alpha: 0.5), softness: 4, offset: Vector([0, 4]))
            let raster = try Tests.drawn(
                [Tests.fill(Tests.rectangle(-100, -100, 300, 300), white), Self.pane(Picture.Glass(.body(.init())), shadow: shadow)],
                on: Tests.canvas(80, 60)
            )
            #expect(Tests.at(raster, 40, 53).color.red < 0.9)
            #expect(Tests.close(Tests.at(raster, 40, 30), Tests.passed(white.pixel), within: 1e-5))
            #expect(Tests.at(raster, 40, 2) == white.pixel || Tests.at(raster, 40, 2).color.red > 0.99)
        }

        @Test
        func `Drawing a pane is the same twice`() throws {
            let glass = Picture.Glass(
                .body(.init(index: 1.5, abbe: 25)),
                tint: Picture.Color(red: 0.9, green: 0.95, blue: 1, alpha: 0.1),
                frost: 7,
                adaptation: .init(toward: .white, strength: 0.4)
            )
            let picture = Picture(Self.stripes + [Self.pane(glass, distance: 6, shadow: .init())])
            let once = try Tests.drawn(picture, on: Tests.canvas(80, 60))
            #expect(try Tests.drawn(picture, on: Tests.canvas(80, 60)) == once)
        }

        @Test
        func `Frost blurs what a pane shows`() throws {
            let clear = try Tests.drawn(Picture(Self.stripes + [Self.pane(Picture.Glass(.body(.init(index: 1))))]), on: Tests.canvas(80, 60))
            let frosted = try Tests.drawn(Picture(Self.stripes + [Self.pane(Picture.Glass(.body(.init(index: 1)), frost: 4))]), on: Tests.canvas(80, 60))
            let spread = (36..<44).map { Tests.at(frosted, UInt($0), 30).color.red }
            let sharp = (36..<44).map { Tests.at(clear, UInt($0), 30).color.red }
            #expect((spread.max()! - spread.min()!) < 0.2)
            #expect((sharp.max()! - sharp.min()!) > 0.9)
        }

        static func over(_ glass: Picture.Glass) throws(Picture.Renderer.Error) -> Tests.Canvas {
            try Tests.drawn(Picture(stripes + [pane(glass)]), on: Tests.canvas(80, 60))
        }

        @Test
        func `Frost that is no number is no frost`() throws {
            let body = Picture.Glass.Surface.body(.init(index: 1.5))
            #expect(try Self.over(Picture.Glass(body, frost: .nan)) == Self.over(Picture.Glass(body)))
        }

        @Test(arguments: [1e6, 1e300])
        func `Frost whose blur would read more pixels than a sheet may hold is refused`(frost: Double) {
            #expect(throws: Picture.Renderer.Error.unsupported) { try Self.over(Picture.Glass(.body(.init()), frost: frost)) }
        }

        @Test(arguments: [1e300, .infinity, .nan])
        func `A skin that bends without bound leaves the picture outside the pane alone`(bend: Double) throws {
            let plain = try Tests.drawn(Picture(Self.stripes), on: Tests.canvas(80, 60))
            let bent = try Self.over(Picture.Glass(.skin(bend: bend)))
            for (x, y) in Tests.positions(80, 60) where Self.region.distance(to: Tests.at(Double(x) + 0.5, Double(y) + 0.5)) > 1.5 {
                #expect(Tests.at(bent, x, y) == Tests.at(plain, x, y))
            }
        }

        @Test
        func `Frost kept coarser from a deviation of 6 on reads as the full blur, within a hundredth of a step`() throws {
            let step: [Picture.Element] = [
                Tests.fill(Tests.rectangle(-40, -40, 200, 160), .black),
                Tests.fill(Tests.rectangle(60, -40, 100, 160), .white),
            ]
            for deviation in [6.0, 9, 12, 24] {
                let glass = Picture.Glass(.body(.init(index: 1)), frost: deviation)
                let pane = Picture.Glass.Pane(.rectangle(.init(llx: 20, lly: 15, urx: 100, ury: 65), radius: 8), glass: glass, thickness: 6, boundary: 10)
                let frosted = try Tests.drawn(Picture(step + [.pane(pane)]), on: Tests.canvas(120, 80))
                let blurred = try Tests.drawn([.layer(Picture.Layer(Picture(step), effects: [.blur(.init(deviation: deviation))]))], on: Tests.canvas(120, 80))
                for x in (UInt(32)..<88) {
                    for y: UInt in [32, 40, 48] {
                        let apart = abs(Tests.at(frosted, x, y).color.red - Tests.at(blurred, x, y).color.red)
                        #expect(apart <= 0.01, "deviation \(deviation) at (\(x), \(y)): \(apart)")
                    }
                }
            }
        }

        @Test
        func `Two panes that come close join by a neck that follows their distance`() throws {
            func drawn(_ gap: Double) throws -> Tests.Canvas {
                let a = Picture.Plane.Region.ball(try .init(center: Tests.at(40 - 10 - gap / 2, 30), radius: .quantized(10)))
                let b = Picture.Plane.Region.ball(try .init(center: Tests.at(40 + 10 + gap / 2, 30), radius: .quantized(10)))
                let glass = Picture.Glass(.body(.init(index: 1)), tint: Picture.Color(red: 1, green: 0, blue: 0, alpha: 1))
                let pane = Picture.Glass.Pane(.union([a, b], radius: 12), glass: glass, thickness: 4, boundary: 4)
                return try Tests.drawn([Tests.fill(Tests.rectangle(0, 0, 80, 60), .white), .pane(pane)], on: Tests.canvas(80, 60))
            }
            #expect(Tests.at(try drawn(20), 40, 30) == Picture.Color.white.pixel)
            #expect(Tests.close(Tests.at(try drawn(2), 40, 30), Tests.red.pixel, within: 1e-4))
        }

        @Test
        func `Dispersion fans a white line behind the rim into colours, keeps white white and changes nothing without it`() throws {
            let line: [Picture.Element] = [Tests.fill(Tests.rectangle(0, 0, 80, 60), .black), Tests.fill(Tests.rectangle(20, 0, 2, 60), .white)]
            func drawn(_ abbe: Double, over picture: [Picture.Element]) throws -> Tests.Canvas {
                try Tests.drawn(Picture(picture + [Self.pane(Picture.Glass(.body(.init(index: 1.5, abbe: abbe))), distance: 12)]), on: Tests.canvas(80, 60))
            }
            let fanned = try drawn(12, over: line)
            let most = fanned.pixels.map { abs($0.color.red - $0.color.blue) }.max() ?? 0
            #expect(most > 0.15)
            let plain = try drawn(.infinity, over: line)
            for pixel in plain.pixels { #expect(abs(pixel.color.red - pixel.color.blue) < 1e-5) }
            let white = [Tests.fill(Tests.rectangle(-100, -100, 300, 300), .white)]
            let whiteFanned = try drawn(12, over: white)
            for (x, y) in Tests.positions(80, 60) where Self.region.distance(to: Tests.at(Double(x) + 0.5, Double(y) + 0.5)) < -12 {
                #expect(abs(Tests.at(whiteFanned, x, y).color.red - Tests.at(whiteFanned, x, y).color.blue) < 1e-4)
            }
            #expect(Tests.close(try drawn(1e12, over: line), plain, within: 1e-4))
        }

        @Test
        func `A pane mirrors the studio by Fresnel's share and never darkens for it`() throws {
            let black = [Tests.fill(Tests.rectangle(-100, -100, 300, 300), .black)]
            let glass = Picture.Glass(.body(.init(index: 1.5)))
            let white = Picture.Studio(backdrop: .init(uniform: Picture.Color.white.radiance()))
            let dark = try Tests.drawn(Picture(black + [Self.pane(glass)]), on: Tests.canvas(80, 60))
            let bright = try Tests.drawn(Picture(black + [.group(.init([Self.pane(glass)], studio: white))]), on: Tests.canvas(80, 60))
            let headOn = Refraction.Interface(from: .vacuum, into: 1.5).reflectance(cosine: 1)
            #expect(Tests.at(dark, 40, 30).color.red < 1e-6)
            #expect(abs(Double(Tests.at(bright, 40, 30).color.red) - headOn * (2 - headOn)) < 0.01)
            for (a, b) in zip(bright.pixels, dark.pixels) { #expect(a.color.red >= b.color.red - 1e-6) }
        }

        @Test
        func `A pane kept as an image mirrors the studio of the group its image stands in, as it does drawn there`() throws {
            let black = [Tests.fill(Tests.rectangle(-100, -100, 300, 300), .black)]
            let scene = Picture(black + [Self.pane(Picture.Glass(.body(.init(index: 1.5))))])
            let white = Picture.Studio(backdrop: .init(uniform: Picture.Color.white.radiance()))
            let frame = Picture.Plane.Rectangle(llx: 0, lly: 0, urx: 80, ury: 60)
            let kept: Picture.Element = .fill(Tests.rectangle(0, 0, 80, 60), .image(Picture.Image(scene, in: frame, scale: 1)))
            let there = try Tests.drawn([.group(.init(scene, studio: white))], on: Tests.canvas(80, 60))
            let lit = try Tests.drawn([.group(.init([kept], studio: white))], on: Tests.canvas(80, 60))
            let dark = try Tests.drawn([kept], on: Tests.canvas(80, 60))
            #expect(Tests.close(lit, there, within: 1e-4))
            #expect(Tests.close(dark, try Tests.drawn(scene, on: Tests.canvas(80, 60)), within: 1e-4))
            #expect(Tests.at(lit, 40, 30).color.red > Tests.at(dark, 40, 30).color.red + 0.05)
        }

        @Test
        func `A pane takes a rectangle with continuous corners as any region`() throws {
            let colour = Picture.Color(red: 0.2, green: 0.6, blue: 0.9)
            let shape = Picture.Plane.Superellipse(.init(llx: 10, lly: 10, urx: 70, ury: 50), radius: 16, exponent: 5)
            let pane = Picture.Glass.Pane(.superellipse(shape), glass: Picture.Glass(.body(.init(index: 1.5))), thickness: 6, boundary: 8, distance: 4)
            let raster = try Tests.drawn([Tests.fill(Tests.rectangle(-100, -100, 300, 300), colour), .pane(pane)], on: Tests.canvas(80, 60))
            #expect(Tests.close(Tests.at(raster, 40, 30), Tests.passed(colour.pixel), within: 2e-4))
            #expect(Tests.at(raster, 11, 11) == colour.pixel)
            let corner = Picture.Plane.Region.superellipse(shape).distance(to: Tests.at(11, 11))
            #expect(corner > 0)
        }
    }
#endif
