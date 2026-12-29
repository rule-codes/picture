import Picture
import Picture_Test_Support
import Testing

@Suite
struct `Picture.Sample Tests` {
    typealias Tests = `Picture Tests`

    static func raster(_ pixels: [Picture.Pixel]) throws -> Raster<Picture.Pixel> {
        try Raster(width: Cardinal(UInt(pixels.count)), height: 1, pixels: pixels)
    }

    @Test
    func `A polygon runs through its corners and back to the first, and without corners it is empty`() throws {
        let corners = [Tests.at(1, 2), Tests.at(5, 2), Tests.at(3, 7)]
        let path = Picture.Sample.polygon(corners)
        let only = try #require(path.subpaths.first)
        #expect(path.subpaths.count == 1 && only.start == corners[0] && only.isClosed)
        #expect(
            only.segments == [
                .line(.init(start: corners[0], end: corners[1])), .line(.init(start: corners[1], end: corners[2])), .line(.init(start: corners[2], end: corners[0])),
            ]
        )
        #expect(Picture.Sample.polygon([]) == Picture.Plane.Path(subpaths: []))
    }

    @Test
    func `The distance of two rasters is the largest difference of one component`() throws {
        let black = Tests.pixel(0, 0, 0, 1)
        for (other, distance) in [
            (Tests.pixel(0.5, 0.25, 0, 1), Float(0.5)), (Tests.pixel(0, 0.75, 0.25, 1), 0.75), (Tests.pixel(0.25, 0, 0.625, 1), 0.625), (Tests.pixel(0, 0, 0, 0.125), 0.875),
        ] {
            #expect(Picture.Sample.distance(try Self.raster([black, black]), try Self.raster([black, other])) == distance)
            #expect(Picture.Sample.distance(try Self.raster([other]), try Self.raster([black])) == distance)
        }
    }

    @Test
    func `Two rasters agree where no level is over two apart and at most one in a thousand is over one`() throws {
        func gray(_ level: Int) -> Picture.Pixel { Picture.Color(gray: Float(level) / 255).pixel }
        let base = try Self.raster([Picture.Pixel](repeating: gray(100), count: 2000))
        func beside(_ levels: [Int]) throws -> (agree: Bool, worst: Int, beyond: Int) {
            Picture.Sample.agree(base, try Self.raster(levels.map(gray) + [Picture.Pixel](repeating: gray(100), count: 2000 - levels.count)))
        }
        #expect(try beside([101, 99]) == (true, 1, 0))
        #expect(try beside([102, 98]) == (true, 2, 2))
        #expect(try beside([102, 98, 102]) == (false, 2, 3))
        #expect(try beside([103]) == (false, 3, 1))
    }
}
