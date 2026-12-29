import Picture
import Testing

extension `Picture Tests` {
    @Suite
    struct `A picture kept as an image is drawn once, at a scale, through a renderer` {}
}

extension `Picture Tests`.`A picture kept as an image is drawn once, at a scale, through a renderer` {
    typealias Tests = `Picture Tests`

    static let grey = Tests.pixel(0.25, 0.25, 0.25, 0.5)

    static let stub = Picture.Renderer(render: { (_: borrowing Picture, raster: inout Raster<Picture.Pixel>) throws(Picture.Renderer.Error) in
        raster = raster.map { grey.composited(over: $0, operator: .sourceOver, blend: .normal, coverage: 1) }
    })

    static func rectangle(_ x: Double, _ y: Double, _ width: Double, _ height: Double) -> Picture.Plane.Rectangle {
        Picture.Plane.Rectangle(llx: .quantized(x), lly: .quantized(y), urx: .quantized(x + width), ury: .quantized(y + height))
    }

    @Test
    func `The raster has scale pixels to a unit, rounded up, and starts transparent`() throws {
        let image = try Picture.Image([Tests.shape(4, .white)], in: Self.rectangle(3, -2, 2.5, 1), scale: 4, through: Self.stub)
        #expect(Tests.raster(of: image).width == 10)
        #expect(Tests.raster(of: image).height == 4)
        #expect(Tests.raster(of: image).pixels.allSatisfy { $0 == Self.grey })
        let ragged = try Picture.Image(.empty, in: Self.rectangle(0, 0, 2.1, 0.2), scale: 3, through: Self.stub)
        #expect(Tests.raster(of: ragged).width == 7)
        #expect(Tests.raster(of: ragged).height == 1)
    }

    @Test
    func `The placement puts the raster's first corner at the rectangle's and a pixel at one part in scale`() throws {
        let image = try Picture.Image(.empty, in: Self.rectangle(3, -2, 2.5, 1), scale: 4, through: Self.stub)
        #expect(image.placement == Matrix<3, 3, Double>(Picture.Transform(rows: [[0.25, 0, 3], [0, 0.25, -2]])))
        #expect(image.sampling == .bilinear)
        #expect(image.edge == .constant(.transparent))
        #expect(Tests.close(image.pixel(at: Tests.at(4, -1.5)), Self.grey))
        #expect(image.pixel(at: Tests.at(2.5, -1.5)) == .transparent)
        #expect(image.pixel(at: Tests.at(6, -1.5)) == .transparent)
    }

    @Test
    func `Samples do not change the raster's size`() throws {
        let image = try Picture.Image(.empty, in: Self.rectangle(0, 0, 5, 3), scale: 2, samples: 3, through: Self.stub)
        #expect(Tests.raster(of: image).width == 10)
        #expect(Tests.raster(of: image).height == 6)
        #expect(Tests.raster(of: image).pixels.allSatisfy { Tests.close($0, Self.grey) })
    }

    @Test
    func `A rectangle with no area and a scale that is not positive and finite are unsupported`() {
        for (rectangle, scale) in [
            (Self.rectangle(0, 0, 0, 3), 1.0), (Self.rectangle(0, 0, 3, 0), 1.0), (Self.rectangle(0, 0, -1, 3), 1.0),
            (Self.rectangle(0, 0, 3, 3), 0.0), (Self.rectangle(0, 0, 3, 3), -2.0), (Self.rectangle(0, 0, 3, 3), .infinity),
            (Self.rectangle(0, 0, 3, 3), .nan), (Self.rectangle(0, 0, .infinity, 3), 1.0), (Self.rectangle(0, 0, 3, 3), 1e12),
        ] {
            #expect(throws: Picture.Renderer.Error.unsupported) {
                try Picture.Image(.empty, in: rectangle, scale: scale, through: Self.stub)
            }
        }
    }

    @Test
    func `A side of as many pixels as a signed 32-bit number counts, samples included, is unsupported`() {
        let most = Double(Int32.max)
        for (rectangle, samples) in [
            (Self.rectangle(0, 0, most, 1), Cardinal.one), (Self.rectangle(0, 0, 1, most), 1),
            (Self.rectangle(0, 0, 1, 1), Cardinal(UInt(Int32.max))), (Self.rectangle(0, 0, 4, 1), Cardinal(UInt(Int.max))), (Self.rectangle(0, 0, 1, 4), Cardinal(UInt(Int.max))),
        ] {
            #expect(throws: Picture.Renderer.Error.unsupported) {
                try Picture.Image(.empty, in: rectangle, scale: 1, samples: samples, through: Self.stub)
            }
        }
    }

    @Test
    func `An image made without a renderer names its picture, stands where the drawn one will, and paints nothing yet`() throws {
        let picture: Picture = [Tests.shape(4, .white)]
        let named = Picture.Image(picture, in: Self.rectangle(3, -2, 2.5, 1), scale: 4, samples: 2, sampling: .nearest, edge: .extend)
        #expect(Tests.source(of: named) == Picture.Image.Source(picture, in: Self.rectangle(3, -2, 2.5, 1), scale: 4, samples: 2))
        #expect(Tests.raster(of: named).isEmpty)
        #expect(named.placement == Matrix<3, 3, Double>(Picture.Transform(rows: [[0.25, 0, 3], [0, 0.25, -2]])))
        #expect(named.pixel(at: Tests.at(4, -1.5)) == .transparent)
        let drawn = try named.drawn(through: Self.stub)
        #expect(drawn == (try Picture.Image(picture, in: Self.rectangle(3, -2, 2.5, 1), scale: 4, samples: 2, sampling: .nearest, edge: .extend, through: Self.stub)))
        #expect(Tests.source(of: drawn) == nil)
        #expect(Tests.raster(of: drawn).width == 10)
        #expect(try drawn.drawn(through: .absent) == drawn)
        #expect(throws: Picture.Renderer.Error.absent) { try named.drawn(through: .absent) }
    }

    @Test
    func `The renderer's own failure is the image's`() {
        #expect(throws: Picture.Renderer.Error.absent) {
            try Picture.Image(.empty, in: Self.rectangle(0, 0, 3, 3), scale: 1, through: .absent)
        }
    }
}

extension `Picture Tests` {
    @Suite
    struct `A source is hashed once, when it is made` {}
}

extension `Picture Tests`.`A source is hashed once, when it is made` {
    typealias Source = Picture.Image.Source

    static let rectangle = Picture.Plane.Rectangle(llx: 0, lly: 0, urx: 8, ury: 6)

    static func picture(_ level: Float) -> Picture {
        let raster = Raster(width: 64, height: 64) { _, _ in Picture.Color(red: level, green: 0.5, blue: 0.25).pixel } ?? .empty
        let corners: [Picture.Plane.Point<2>] = [.init([0, 0]), .init([8, 0]), .init([8, 6]), .init([0, 6])]
        let sides = zip(corners, corners.dropFirst() + corners.prefix(1)).map { Picture.Plane.Path.Segment.line(.init(start: $0, end: $1)) }
        let path = Picture.Plane.Path(subpaths: [.init(start: corners[0], segments: sides, isClosed: true)])
        return [.fill(path, .image(Picture.Image(raster)))]
    }

    @Test
    func `Sources made apart from equal parts are equal and hash alike, and any differing part tells them apart`() {
        let first = Source(Self.picture(0.5), in: Self.rectangle, scale: 2, samples: 2)
        let second = Source(Self.picture(0.5), in: Self.rectangle, scale: 2, samples: 2)
        #expect(first == second)
        #expect(first.hashValue == second.hashValue)
        #expect(Set([first, second]).count == 1)
        #expect(first != Source(Self.picture(0.6), in: Self.rectangle, scale: 2, samples: 2))
        #expect(first != Source(Self.picture(0.5), in: Self.rectangle, scale: 3, samples: 2))
        #expect(first != Source(Self.picture(0.5), in: Self.rectangle, scale: 2, samples: 1))
        #expect(first != Source(Self.picture(0.5), in: .init(llx: 0, lly: 0, urx: 8, ury: 7), scale: 2, samples: 2))
    }

    @Test
    func `The hash made once is the hash of the drawing's type and value`() {
        let source = Source(Self.picture(0.5), in: Self.rectangle, scale: 2, samples: 2)
        var parts = Hasher()
        parts.combine(ObjectIdentifier(Picture.Image.Part.self))
        parts.combine(Picture.Image.Part(Self.picture(0.5), in: Self.rectangle, scale: 2, samples: 2))
        var once = Hasher()
        once.combine(parts.finalize())
        #expect(source.hashValue == once.finalize())
    }

    @Test
    func `A part whose renderer leaves no pixels to reduce is unsupported`() {
        let emptying = Picture.Renderer(render: { (_: borrowing Picture, raster: inout Raster<Picture.Pixel>) throws(Picture.Renderer.Error) in raster = .empty })
        #expect(throws: Picture.Renderer.Error.unsupported) {
            try Picture.Image(.empty, in: .init(llx: 0, lly: 0, urx: 4, ury: 4), scale: 1, samples: 2, through: emptying)
        }
    }

    @Test
    func `An image is equal to one of the same content, and never pixels to a drawing`() throws {
        let raster = try Raster<Picture.Pixel>(width: 1, height: 1, pixels: [.transparent])
        let pixels = Picture.Image(raster, placement: Matrix<3, 3, Double>.identity)
        var drawing = pixels
        drawing.content = .drawing(.init(.empty, in: .init(llx: 0, lly: 0, urx: 1, ury: 1), scale: 1))
        #expect(pixels != drawing && drawing != pixels)
        for change: (inout Picture.Image) -> Void in [
            { $0.placement = Matrix<3, 3, Double>(rows: [[2, 0, 0], [0, 1, 0], [0, 0, 1]]) }, { $0.sampling = .nearest }, { $0.edge = .wrap },
        ] {
            var other = pixels
            change(&other)
            #expect(other != pixels)
        }
        let black = Picture.Image(try Raster<Picture.Pixel>(width: 1, height: 1, pixels: [Picture.Color.black.pixel]), placement: Matrix<3, 3, Double>.identity)
        #expect(black != pixels && black.hashValue != pixels.hashValue)
        #expect(drawing == drawing && pixels == Picture.Image(raster, placement: Matrix<3, 3, Double>.identity))
    }

    @Test
    func `A placement that cannot be undone shows nothing, and so does a point with no place in the picture`() throws {
        let white = try Raster<Picture.Pixel>(width: 1, height: 1, pixels: [Picture.Color.white.pixel])
        let flat = Picture.Image(white, placement: Matrix<3, 3, Double>(rows: [[1, 0, 0], [0, 1, 0], [1, 0, 0]]), edge: .extend)
        #expect(Picture.Image.Sampler(flat).inverse == nil)
        #expect(flat.pixel(at: `Picture Tests`.at(0, 0)) == .transparent)
        let extended = Picture.Image(white, placement: Matrix<3, 3, Double>.identity, edge: .extend)
        #expect(extended.pixel(at: `Picture Tests`.at(1e300, 0)) == Picture.Color.white.pixel)
        #expect(extended.pixel(at: `Picture Tests`.at(.infinity, 0)) == .transparent)
        #expect(extended.pixel(at: `Picture Tests`.at(0, .nan)) == .transparent)
    }

    @Test
    func `A part drafted at a half is drawn at half its scale and shown as large, with the parts inside it drafted too`() throws {
        let box = Picture.Plane.Rectangle(llx: 2, lly: 3, urx: 10, ury: 9)
        let inner: Picture = [.image([`Picture Tests`.shape(1, .white)], in: box, scale: 4)]
        let image = Picture.Image(inner, in: box, scale: 2, samples: 3)
        guard case .drawing(let source) = image.content else { throw Missing() }
        #expect(source.pictures == [inner])
        #expect(inner.drafted(at: 0.5) != inner)
        let half = try #require(source.drawing(at: 0.5)?.drawing(as: Picture.Image.Part.self))
        #expect(half == Picture.Image.Part(inner.drafted(at: 0.5), in: box, scale: 1, samples: 3))
        let drafted = image.drafted(at: 0.5)
        #expect(drafted.content == .drawing(.init(half)))
        #expect(drafted.placement == Matrix<3, 3, Double>(half.placement))
        for fraction in [1, 0, -1, Double.infinity] {
            #expect(source.drawing(at: fraction) == nil && image.drafted(at: fraction) == image)
            #expect(inner.drafted(at: fraction) == inner)
        }
    }

    @Test
    func `An image placed in perspective is read where the perspective puts it`() throws {
        let (black, white) = (Picture.Color.black.pixel, Picture.Color.white.pixel)
        let raster = try Raster<Picture.Pixel>(width: 2, height: 1, pixels: [black, white])
        let image = Picture.Image(raster, placement: Matrix<3, 3, Double>(rows: [[1, 0, 0], [0, 1, 0], [0.5, 0, 1]]), sampling: .nearest)
        #expect(image.pixel(at: `Picture Tests`.at(1.5 / 1.75, 0.5 / 1.75)) == white)
        #expect(image.pixel(at: `Picture Tests`.at(0.5 / 1.25, 0.5 / 1.25)) == black)
        #expect(image.pixel(at: `Picture Tests`.at(1.5, 0.5)) == .transparent)
    }

    struct Missing: Swift.Error {}
}
