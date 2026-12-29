import Numeric
import Picture
import Testing

extension `Picture Tests` {
    @Suite
    struct `A kaleidoscope of n mirrors is symmetric under them, with seams on them and spokes between` {}
}

extension `Picture Tests`.`A kaleidoscope of n mirrors is symmetric under them, with seams on them and spokes between` {
    typealias Tests = `Picture Tests`
    typealias Kaleidoscope = Picture.Effect.Kaleidoscope

    static let center = Tests.at(31, -12)

    static let points: [Picture.Plane.Point<2>] = (1...60).map { step in
        let angle = Double(step) * 0.7193
        let radius = 0.37 * Double(step)
        return Tests.at(center[0] + radius * Double.cos(angle), center[1] + radius * Double.sin(angle))
    }

    static func turned(_ point: Picture.Plane.Point<2>, by angle: Double) -> Picture.Plane.Point<2> {
        let (x, y) = (point[0] - center[0], point[1] - center[1])
        return Tests.at(center[0] + x * Double.cos(angle) - y * Double.sin(angle), center[1] + x * Double.sin(angle) + y * Double.cos(angle))
    }

    static func mirrored(_ point: Picture.Plane.Point<2>, in angle: Double) -> Picture.Plane.Point<2> {
        let (x, y) = (point[0] - center[0], point[1] - center[1])
        let (c, s) = (Double.cos(2 * angle), Double.sin(2 * angle))
        return Tests.at(center[0] + x * c + y * s, center[1] + x * s - y * c)
    }

    @Test
    func `It reads the same point after a turn by one sector and after a reflection in any mirror`() {
        for count in [1, 2, 3, 5, 6, 8, 12] {
            let kaleidoscope = Kaleidoscope(center: Self.center, segments: Cardinal(UInt(count)), rotation: Angle.Radian.Value(0.4))
            let sector = 2 * Double.pi / Double(count)
            for point in Self.points {
                let source = kaleidoscope.source(of: point)
                #expect(Tests.close(kaleidoscope.source(of: Self.turned(point, by: sector)), source, within: 1e-9))
                for mirror in (0..<count) {
                    let line = 0.4 + Double(mirror) * sector / 2
                    #expect(Tests.close(kaleidoscope.source(of: Self.mirrored(point, in: line)), source, within: 1e-9), "\(count) mirrors, mirror \(mirror)")
                }
            }
        }
    }

    @Test
    func `Its 2n wedges alternate between the first and its mirror image, so the spokes close for any n`() {
        for count in [1, 3, 6, 7] {
            let kaleidoscope = Kaleidoscope(center: Self.center, segments: Cardinal(UInt(count)))
            let wedge = Double.pi / Double(count)
            for index in (0..<(2 * count)) {
                let point = Self.turned(Tests.at(Self.center[0] + 5, Self.center[1]), by: (Double(index) + 0.5) * wedge)
                #expect(kaleidoscope.wedge(of: point) == Ordinal(UInt(index)))
                #expect(kaleidoscope.spoke(at: point, footprint: 0) == (index % 2 == 1 ? 1 : 0))
                let opposite = Self.turned(point, by: Double.pi)
                let facing = kaleidoscope.spoke(at: opposite, footprint: 0) == kaleidoscope.spoke(at: point, footprint: 0)
                #expect(facing == (count % 2 == 0), "a spoke faces a spoke across the centre only for an even count")
            }
        }
    }

    @Test
    func `Spokes and seam are kept by a turn of one sector, and a reflection in a mirror exchanges spokes for the rest`() {
        let spokes = Picture.Color(red: 0, green: 0, blue: 0)
        let kaleidoscope = Kaleidoscope(
            center: Self.center,
            segments: 6,
            rotation: Angle.Radian.Value(0.4),
            seam: .init(Picture.Color(red: 1, green: 1, blue: 1), width: 0.8),
            spokes: spokes
        )
        let read = Tests.pixel(0.2, 0.4, 0.6, 1)
        let sector = Double.pi / 3
        for point in Self.points {
            let pixel = kaleidoscope.pixel(read, at: point, footprint: 1)
            #expect(Tests.close(kaleidoscope.pixel(read, at: Self.turned(point, by: sector), footprint: 1), pixel, within: 1e-5))
            let spoke = kaleidoscope.spoke(at: point, footprint: 1)
            #expect(Tests.close(kaleidoscope.spoke(at: Self.mirrored(point, in: 0.4), footprint: 1), 1 - spoke, within: 1e-9))
            #expect(Tests.close(kaleidoscope.seam(at: Self.mirrored(point, in: 0.4 + sector / 2), footprint: 1), kaleidoscope.seam(at: point, footprint: 1), within: 1e-9))
        }
    }

    @Test
    func `The seam lies on the mirror edges, full there and gone half a footprint past its half width`() {
        let kaleidoscope = Kaleidoscope(center: Self.center, segments: 8, rotation: Angle.Radian.Value(0.1), seam: .init(.init(red: 1, green: 1, blue: 1), width: 3))
        for edge in (0..<16) {
            for radius in [2.0, 10, 50] {
                let on = Self.turned(Tests.at(Self.center[0] + radius, Self.center[1]), by: 0.1 + Double(edge) * Double.pi / 8)
                #expect(Tests.close(kaleidoscope.distance(of: on), 0, within: 1e-9))
                #expect(kaleidoscope.seam(at: on, footprint: 1) == 1)
                #expect(Tests.close(kaleidoscope.seam(at: Self.mirrored(on, in: 0.1 + Double(edge) * Double.pi / 8 + 0.0001), footprint: 1), 1, within: 1e-9))
            }
        }
        let between = Self.turned(Tests.at(Self.center[0] + 50, Self.center[1]), by: 0.1 + Double.pi / 16)
        #expect(kaleidoscope.distance(of: between) > 2)
        #expect(kaleidoscope.seam(at: between, footprint: 1) == 0)
        let thin = Kaleidoscope(center: Self.center, segments: 8, rotation: Angle.Radian.Value(0.1), seam: .init(.init(red: 1, green: 1, blue: 1), width: 0.25))
        let on = Self.turned(Tests.at(Self.center[0] + 20, Self.center[1]), by: 0.1)
        #expect(Tests.close(thin.seam(at: on, footprint: 1), 0.25, within: 1e-12))
        #expect(Kaleidoscope(center: Self.center, segments: 8).seam(at: on, footprint: 1) == 0)
    }

    @Test
    func `A pixel wholly on a spoke or a seam has its colour, and one on neither is the one read`() {
        let (dark, light) = (Picture.Color(red: 0.25, green: 0, blue: 0), Picture.Color(red: 1, green: 1, blue: 0.5))
        let kaleidoscope = Kaleidoscope(center: Self.center, segments: 6, seam: .init(light, width: 2), spokes: dark)
        let read = Tests.pixel(0.2, 0.4, 0.6, 1)
        func pixel(at wedges: Double) -> Picture.Pixel {
            kaleidoscope.pixel(read, at: Self.turned(Tests.at(Self.center[0] + 40, Self.center[1]), by: wedges * Double.pi / 6), footprint: 1)
        }
        #expect(pixel(at: 0.5) == read)
        #expect(Tests.close(pixel(at: 1.5), dark.pixel))
        #expect(Tests.close(pixel(at: 1), light.pixel))
    }

    @Test
    func `A wedge whose number no count can hold has none`() {
        let countless = Kaleidoscope(center: Self.center, segments: Cardinal(UInt(Int.max)), rotation: Angle.Radian.Value(1e-17))
        #expect(countless.wedge(of: Tests.at(Self.center[0] + 5, Self.center[1])) == nil)
    }

    @Test
    func `Without spokes and seam the pixel is the one read, and a point in the first wedge is held`() {
        let plain = Kaleidoscope(center: Self.center, segments: 5, rotation: Angle.Radian.Value(0.2))
        let read = Tests.pixel(0.1, 0.2, 0.3, 0.9)
        for point in Self.points {
            #expect(plain.pixel(read, at: point, footprint: 1) == read)
            #expect(plain.holds(plain.source(of: point)))
        }
        #expect(plain.holds(Self.center))
        #expect(!plain.holds(Self.turned(Tests.at(Self.center[0] + 4, Self.center[1]), by: 0.2 + 0.9 * Double.pi / 5 * 2)))
    }
}

extension `Picture Tests` {
    @Suite
    struct `Values of a picture that hold at their edges` {}
}

extension `Picture Tests`.`Values of a picture that hold at their edges` {
    typealias Tests = `Picture Tests`

    struct Plain: Picture.Image.Drawing {
        func raster(through renderer: Picture.Renderer) throws(Picture.Renderer.Error) -> Raster<Picture.Pixel> {
            try Raster(width: 1, height: 1, over: Picture.Color.white.pixel)
        }
    }

    @Test
    func `The middle of a kaleidoscope is on no spoke's far side`() {
        let kaleidoscope = Picture.Effect.Kaleidoscope(center: Tests.at(5, 5), segments: 6)
        let middle = kaleidoscope.spoke(at: Tests.at(5, 5), footprint: 1)
        #expect(middle.isFinite && middle >= 0 && middle <= 1)
    }

    @Test
    func `Gradients with the same stops hash alike`() {
        let gradient = Picture.Gradient(evenly: [.black, .white])
        #expect(Set([gradient, Picture.Gradient(evenly: [.black, .white]), Picture.Gradient(evenly: [.white, .black])]).count == 2)
    }

    @Test
    func `A drawing that has no smaller form is its own draft, and an image may hold what was drawn`() throws {
        let image = Picture.Image(Plain(), placement: Picture.Transform.identity)
        #expect(image.drafted(at: 0.5) == image)
        let raster = try Raster<Picture.Pixel>(width: 1, height: 1, repeating: Picture.Color.white.pixel)
        #expect(Tests.raster(of: image.holding(raster)) == raster)
        #expect(image.holding(raster) == image.holding(raster, hash: raster.hashValue) || Tests.raster(of: image.holding(raster, hash: 7)) == raster)
    }

    @Test
    func `A passage through a skin has no length, and a face without a direction moves no light`() {
        let region = Picture.Plane.Region.rectangle(.init(llx: 0, lly: 0, urx: 40, ury: 40), radius: 4)
        let skin = Picture.Glass.Pane(region, glass: .init(.skin(bend: 3)), thickness: 8, boundary: 6)
        let through = Picture.Glass.Pane.Passage(through: skin, at: Tests.at(2, 20), for: region.sample(at: Tests.at(2, 20)))
        #expect(through.length == 0)
        #expect(through.offset(for: 1.5) == skin.glass.offset(for: through.normal))
        let body = Picture.Glass.Pane(region, glass: .init(.body(.init(index: 1.5))), thickness: 8, boundary: 6)
        let under = Picture.Glass.Pane.Passage(pane: body, entry: .init(point: Vector([20, -20, 8]), normal: Vector([.nan, .nan, .nan]), distance: 0))
        #expect(under.strongest(for: 1.5) == nil)
        #expect(under.offset(for: 1.5) == .zero && under.length == 0)
    }

    @Test
    func `Without mirrors there is no wedge, no spoke and no seam, and the picture is read where it stands`() {
        let none = Picture.Effect.Kaleidoscope(center: `Picture Tests`.at(3, 4), segments: 0, seam: .init(.black, width: 5))
        let point = `Picture Tests`.at(7, 9)
        #expect(none.wedge(of: point) == nil)
        #expect(none.distance(of: point) == .infinity)
        #expect(none.spoke(at: point, footprint: 1) == 0)
        #expect(none.seam(at: point, footprint: 1) == 0)
        #expect(none.source(of: point) == point)
        #expect(none.holds(point))
        let one = Picture.Effect.Kaleidoscope(center: `Picture Tests`.at(3, 4), segments: 1, seam: .init(.black, width: 5))
        #expect(one.distance(of: one.center) == 0)
        #expect(one.distance(of: `Picture Tests`.at(.infinity, 0)) == .infinity)
        #expect(one.seam(at: one.center, footprint: 1) == 1)
    }
}
