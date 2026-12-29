import Byte
import NIST_FIPS_180
import Testing

@testable import Picture_Coder

#if Coder
    @Suite struct `Coder Tests` {
        typealias Point = Picture.Plane.Point<2>

        static let square: Picture.Plane.Path = {
            let corners: [Point] = [.init([1, 1]), .init([9.5, 1]), .init([9.5, 7.25]), .init([1, 7.25])]
            let sides = zip(corners, corners.dropFirst() + corners.prefix(1)).map { start, end in
                Picture.Plane.Path.Segment.line(.init(start: start, end: end))
            }
            return Picture.Plane.Path(subpaths: [.init(start: corners[0], segments: sides, isClosed: true)])
        }()

        static func curves() throws -> Picture.Plane.Path {
            let segments: [Picture.Plane.Path.Segment] = [
                .line(.init(start: .init([0, 0]), end: .init([3, 0.125]))),
                .bezier(try .init(controlPoints: [.init([3, 0.125]), .init([4, 2]), .init([5, -1]), .init([6, 0])])),
                .arc(
                    try #require(
                        Picture.Plane.Arc(center: .init([6, 3]), radius: .init(_unchecked: 3), start: .init(_unchecked: -0.5), end: .init(_unchecked: 1.25))
                    )
                ),
                .ellipticalArc(
                    try #require(
                        Picture.Plane.Ellipse.Arc(
                            center: .init([2, 2]),
                            semiaxes: .init(major: 4, minor: 1.5),
                            orientation: .init(_unchecked: 0.3),
                            start: .init(_unchecked: 0),
                            end: .init(_unchecked: 2)
                        )
                    )
                ),
            ]
            return Picture.Plane.Path(subpaths: [
                .init(start: .init([0, 0]), segments: segments, isClosed: false),
                .init(start: .init([-1, -1]), segments: [], isClosed: true),
            ])
        }

        static let gradient = Picture.Gradient([
            .init(offset: 0, color: .init(red: 1, green: 0.5, blue: 0.25, alpha: 0.75)),
            .init(offset: 0.4, color: .white),
            .init(offset: 1, color: .init(red: 0, green: 0, blue: 1)),
        ])

        static let glass = Picture.Glass(
            .body(.init(index: 1.52, abbe: 59)),
            tint: .init(red: 0.9, green: 0.95, blue: 1, alpha: 0.1),
            frost: 3,
            gain: 1.1,
            saturation: 0.8,
            adaptation: .init(toward: .black, strength: 0.25)
        )

        static func scene() throws -> Picture.Scene {
            let projection = try Projection<Double>(.perspective, left: -1, right: 1, bottom: -0.75, top: 0.75, near: 1, far: 100, depth: .unit)
            let mesh = try Mesh<Point::Point<3, Double>>(
                vertices: [.init(coordinates: Vector([0, 0, 0])), .init(coordinates: Vector([1, 0, 0])), .init(coordinates: Vector([0, 1, -2]))],
                faces: [try Polygon(vertices: [Index(_unchecked: 0), Index(_unchecked: 1), Index(_unchecked: 2)])]
            )
            let materials: [Picture.Scene.Material] = [
                .flat(.white),
                .wireframe(.black, width: 2),
                .points(.white, radius: 0.5),
                .glass(glass, distance: 2),
                .shaded(.init(ramp: gradient, direction: Vector([0, 0.6, 0.8]), sheen: 0.3, sharpness: 4)),
            ]
            return Picture.Scene(
                camera: .init(projection: projection, view: .translation(Vector([0, 0, -5]))),
                viewport: .init(llx: 0, lly: 0, urx: 32, ury: 24),
                models: materials.map { Picture.Scene.Model(mesh, transform: .identity, material: $0) },
                haze: .init(.init(red: 0.5, green: 0.6, blue: 0.7), density: 0.02),
                shadows: [.init()]
            )
        }

        static func everything() throws -> Picture {
            let curves = try Self.curves()
            let effects: [Picture.Effect] = [
                .blur(.init(deviation: 2.5)),
                .zoom(.init(center: .init([4, 4]), amount: 0.25)),
                .chromatic(.init(red: Vector([1, 0]), green: Vector([0, 0.5]), blue: Vector([-1, 0]))),
                .pixelation(.init(origin: .init([0.5, 0.5]), width: 3, height: 2)),
                .kaleidoscope(.init(center: .init([8, 8]), segments: 6, rotation: .init(_unchecked: 0.1), seam: .init(.black, width: 1), spokes: .white)),
                .kaleidoscope(.init(center: .init([8, 8]), segments: 3)),
                .displacement(.init(seed: .init(7, 11), frequency: 0.1, amplitude: 3, phase: 0.5)),
                .swirl(.init(center: .init([2, 3]), radius: 5, angle: .init(_unchecked: 1))),
                .grain(.init(seed: .init(1, 2), amount: 0.2, size: 1.5)),
                .threshold(.init(level: 0.7, knee: 0.1)),
            ]
            let raster = try Raster<Picture.Pixel>(
                width: 2,
                height: 2,
                pixels: [.transparent, Picture.Color.white.pixel, Picture.Color(red: 0.25, green: 0.5, blue: 0.75, alpha: 0.5).pixel, .transparent]
            )
            let pixels = Picture.Image(raster, placement: Matrix<3, 3, Double>.identity, sampling: .nearest, edge: .constant(Picture.Color.black.pixel))
            let part = Picture.Image([.fill(square, .solid(.white))], in: .init(llx: 0, lly: 0, urx: 8, ury: 8), scale: 2, samples: 2, edge: .mirror)
            let paints: [Picture.Paint] = [
                .solid(.init(red: 0.1, green: 0.2, blue: 0.3, alpha: 0.4)),
                .linear(.init(from: .init([0, 0]), to: .init([10, 5]), gradient)),
                .radial(.init(center: .init([3, 3]), radius: 6, gradient)),
                .image(pixels),
                .image(part),
            ]
            let pens: [Picture.Plane.Path.Stroke] = [
                .init(width: .init(_unchecked: 2), join: .miter(limit: Scale([4])), cap: .butt),
                .init(width: .init(_unchecked: 0.5), join: .round, cap: .round),
                .init(width: .init(_unchecked: 1), join: .bevel, cap: .square),
            ]
            let regions: [Picture.Plane.Region] = [
                .ball(.init(center: .init([1, 2]), radius: 3)),
                .rectangle(.init(llx: 0, lly: 0, urx: 4, ury: 3), radius: 0.5),
                .superellipse(.init(.init(llx: 1, lly: 1, urx: 5, ury: 6), radius: 1, exponent: 4)),
                .path(square),
                .union([.ball(.init(center: .init([0, 0]), radius: 1)), .path(curves)], radius: 0.25),
            ]
            var shapes: [Picture.Element] = paints.map { .fill(curves, $0, rule: .evenodd) }
            shapes += zip(pens, paints).map { pen, paint in .stroke(square, paint, pen: pen) }
            shapes.append(.shape(.init(square, fill: .init(.solid(.white)), stroke: .init(.solid(.black), pen: pens[0]))))
            let studio = Picture.Studio(
                backdrop: .init(floor: Vector([0.1, 0.1, 0.1]), horizon: Vector([0.5, 0.5, 0.6]), ceiling: Vector([1, 1, 1]), band: 0.3),
                lights: [
                    try .init(radiance: Vector([2, 2, 2]), toward: Vector<3, Double>([0, -1, -1]).unit, width: 4, height: 1, softness: 0.5, bars: .init(columns: 3, rows: 1, thickness: 0.1)),
                    .init(radiance: Vector([1, 0.5, 0.2]), toward: .x, width: 2, height: 2),
                ]
            )
            let inner = Picture(shapes)
            let panes: [Picture.Element] = regions.enumerated().map { offset, region in
                let pane = Picture.Glass.Pane(
                    region,
                    glass: offset.isMultiple(of: 2) ? glass : Picture.Glass(.skin(bend: 0.5)),
                    thickness: 12,
                    boundary: 6,
                    profile: 2,
                    distance: 1.5,
                    shadows: [.init()]
                )
                return .pane(pane)
            }
            let elements: [Picture.Element] = [
                .group(.init(inner, transform: Picture.Transform(rows: [[1, 0.5, 3], [0, 2, -1]]), clip: .init(curves, rule: .evenodd), studio: studio)),
                .group(.init(inner)),
                .layer(.init(inner, effects: effects, opacity: 0.5, blend: .colorDodge, operator: .destinationOut)),
                .layer(.init([])),
                .sprites(.init([.init(center: .init([1, 1]), radius: 2, color: .white), .init(center: .init([5, 1]), radius: 1, color: .black)], profile: .hard)),
                .sprites(.init([])),
                .scene(try scene()),
            ]
            return Picture(elements + panes)
        }

        @Test func `a picture read back from its bytes is the same picture and writes the same bytes`() throws {
            let picture = try Self.everything()
            let bytes = try picture.bytes()
            let read = try Picture(bytes: bytes)
            #expect(read == picture)
            #expect(try read.bytes() == bytes)
        }

        @Test func `the coder parses what it serializes, and each part's coder its part`() throws {
            let picture = try Self.everything()
            let coder = Picture.Coder()
            var buffer: [Byte] = []
            try coder.serialize(picture, into: &buffer)
            var input = buffer[...]
            #expect(try coder.parse(&input) == picture)
            #expect(input.isEmpty)
            let effect = Picture.Effect.grain(.init(seed: .init(3, 4), amount: 0.5))
            var part = try Picture.Effect.coder.serialize(effect)[...]
            #expect(try Picture.Effect.coder.parse(&part) == effect)
        }

        @Test func `numbers are written little-endian, as their bit patterns`() throws {
            let picture: Picture = [.sprites(.init([.init(center: .init([1, -0.0]), radius: 2, color: .white)], profile: .hard))]
            let bytes = try picture.bytes().map { UInt8(bitPattern: $0) }
            let one: [UInt8] = [1, 0, 0, 0, 0, 0, 0, 0]
            #expect(Array(bytes[0..<8]) == one)
            #expect(bytes[8] == 1)
            #expect(Array(bytes[9..<17]) == one)
            #expect(Array(bytes[17..<25]) == [0, 0, 0, 0, 0, 0, 0xF0, 0x3F])
            #expect(Array(bytes[25..<33]) == [0, 0, 0, 0, 0, 0, 0, 0x80])
            #expect(Array(bytes[33..<41]) == [0, 0, 0, 0, 0, 0, 0, 0x40])
        }

        @Test func `a picture's whole form is these bytes`() throws {
            let path = Picture.Plane.Path(subpaths: [
                .init(
                    start: .init([0, 0]),
                    segments: [
                        .line(.init(start: .init([0, 0]), end: .init([1, 0]))),
                        .arc(try #require(Picture.Plane.Arc(center: .init([0, 0]), radius: .init(_unchecked: 1), start: .init(_unchecked: 0), end: .init(_unchecked: 0.5)))),
                    ],
                    isClosed: true
                )
            ])
            let raster = try Raster<Picture.Pixel>(width: 1, height: 1, pixels: [Picture.Pixel(color: .init(red: 1, green: 0.5, blue: 0.25), alpha: 1)])
            let pixels = Picture.Image(
                raster,
                placement: Matrix<3, 3, Double>.identity,
                sampling: .nearest,
                edge: .constant(Picture.Pixel(color: .init(red: 0, green: 0, blue: 0.5), alpha: 0.5))
            )
            let part = Picture.Image.Part([], in: Picture.Plane.Rectangle(center: .init([2, 1]), halfExtents: .init([2, 1])), scale: 2, samples: 3)
            let drawn = Picture.Image(part, placement: Matrix<3, 3, Double>.identity, sampling: .bilinear, edge: .mirror)
            let picture: Picture = [
                .fill(path, .image(pixels), rule: .evenodd),
                .fill(path, .image(drawn)),
                .sprites(.init([.init(center: .init([1, -0.0]), radius: 2, color: .white)], profile: .soft)),
            ]
            let expected: [UInt8] = [
                0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
                0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
                0x00, 0x01, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
                0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
                0x00, 0xF0, 0x3F, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x02, 0x00, 0x00, 0x00, 0x00,
                0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
                0x00, 0x00, 0xF0, 0x3F, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
                0x00, 0x00, 0xE0, 0x3F, 0x01, 0x03, 0x00, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01,
                0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x80, 0x3F, 0x00, 0x00, 0x00, 0x3F, 0x00,
                0x00, 0x80, 0x3E, 0x00, 0x00, 0x80, 0x3F, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF0, 0x3F, 0x00,
                0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
                0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF0, 0x3F, 0x00,
                0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
                0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF0, 0x3F, 0x00,
                0x03, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x3F, 0x00, 0x00, 0x00,
                0x3F, 0x01, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
                0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01, 0x02, 0x00, 0x00,
                0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
                0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF0, 0x3F, 0x00, 0x00,
                0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x02, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
                0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF0, 0x3F, 0x00,
                0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xE0, 0x3F, 0x01,
                0x03, 0x01, 0x12, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x50, 0x69, 0x63, 0x74, 0x75, 0x72,
                0x65, 0x2E, 0x49, 0x6D, 0x61, 0x67, 0x65, 0x2E, 0x50, 0x61, 0x72, 0x74, 0x00, 0x00, 0x00, 0x00,
                0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x40, 0x00, 0x00, 0x00, 0x00,
                0x00, 0x00, 0xF0, 0x3F, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x40, 0x00, 0x00, 0x00, 0x00,
                0x00, 0x00, 0xF0, 0x3F, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x40, 0x03, 0x00, 0x00, 0x00,
                0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF0, 0x3F, 0x00, 0x00, 0x00, 0x00,
                0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
                0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF0, 0x3F, 0x00, 0x00, 0x00, 0x00,
                0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
                0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF0, 0x3F, 0x01, 0x02, 0x00, 0x00,
                0x01, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xF0,
                0x3F, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x80, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
                0x40, 0x00, 0x00, 0x80, 0x3F, 0x00, 0x00, 0x80, 0x3F, 0x00, 0x00, 0x80, 0x3F, 0x00, 0x00, 0x80,
                0x3F, 0x01,
            ]
            #expect(try picture.bytes().map { UInt8(bitPattern: $0) } == expected)
        }

        @Test func `bytes cut short, of an unknown case or left over are refused`() throws {
            let bytes = try Self.everything().bytes()
            #expect(throws: Picture.Coder.Error.ended) { try Picture(bytes: Array(bytes.dropLast())) }
            #expect(throws: Picture.Coder.Error.trailing(1)) { try Picture(bytes: bytes + [Byte(bitPattern: 0)]) }
            var unknown = bytes
            unknown[8] = Byte(bitPattern: 9)
            #expect(throws: Picture.Coder.Error.unknown(case: 9, of: "Picture.Element")) { try Picture(bytes: unknown) }
        }

        struct Unwritten: Picture.Image.Drawing {
            func raster(through renderer: Picture.Renderer) throws(Picture.Renderer.Error) -> Raster<Picture.Pixel> {
                try Raster(width: 1, height: 1, over: .transparent)
            }
        }

        struct Dots: Picture.Coder.Drawing {
            static var kind: Swift.String { "Coder Tests.Dots" }
            var count: Int

            init(count: Int) { self.count = count }

            func raster(through renderer: Picture.Renderer) throws(Picture.Renderer.Error) -> Raster<Picture.Pixel> {
                try Raster(width: Cardinal(UInt(count)), height: 1, over: .transparent)
            }

            func write(into writer: inout Picture.Coder.Writer) throws(Picture.Coder.Error) {
                writer.count(Cardinal(UInt(count)))
            }

            init(from reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) {
                count = Int(try reader.number())
            }
        }

        @Test func `an equal drawing is written in full once, then as its place, at any depth, and read back`() throws {
            func image(_ picture: Picture) -> Picture.Image {
                Picture.Image(picture, in: Picture.Plane.Rectangle(llx: 0, lly: 0, urx: 8, ury: 8), scale: 1)
            }
            func pass(_ picture: Picture, _ count: Int) -> Picture {
                Picture((0..<count).map { _ in Picture.Element.fill(Self.square, .image(image(picture))) })
            }
            let dots: Picture = pass([.fill(Self.square, .solid(.white))], 1)
            let once = try pass(dots, 1).bytes()
            let four = try pass(dots, 4).bytes()
            #expect(four.count < 2 * once.count + 300)
            let deep = Picture(pass(pass(dots, 4), 4).elements + pass(dots, 1).elements)
            let bytes = try deep.bytes()
            let read = try Picture(bytes: bytes)
            #expect(read == deep)
            #expect(try read.bytes() == bytes)
        }

        @Test func `a digesting writer makes the digest of the bytes a plain one holds`() throws {
            let picture = Picture((0..<1000).map { _ in Picture.Element.fill(Self.square, .solid(.white)) })
            let bytes = try picture.bytes()
            #expect(bytes.count > 1 << 17)
            var writer = Picture.Coder.Writer.digesting()
            try writer.write(picture)
            #expect(writer.bytes.count < 1 << 16)
            var hasher = NIST.FIPS.`180`.SHA256.Hasher()
            hasher.update(bytes)
            #expect(writer.digest() == hasher.finalize())
        }

        @Test func `a digesting writer hands its bytes on when it holds 64 KiB, whatever was written last`() {
            let block = 1 << 16
            let kinds: [(size: Int, write: (inout Picture.Coder.Writer) -> Void)] = [
                (1, { $0.tag(1) }), (1, { $0.bool(true) }), (4, { $0.float(1) }), (8, { $0.number(1) }), (8, { $0.count(1) }), (8, { $0.double(1) }), (8, { $0.text("") }),
                (8, { $0.tagged(Picture.Plane.Length(_unchecked: 1)) }),
            ]
            for (index, kind) in kinds.enumerated() {
                var writer = Picture.Coder.Writer.digesting()
                for _ in 1..<(block / kind.size) { kind.write(&writer) }
                #expect(writer.bytes.count == block - kind.size, "\(index)")
                kind.write(&writer)
                #expect(writer.bytes.isEmpty, "\(index)")
            }
        }

        @Test func `a writer that keeps every byte digests them as one that takes them as it goes`() throws {
            let picture: Picture = [.fill(Self.square, .solid(.white))]
            var plain = Picture.Coder.Writer()
            try plain.write(picture)
            var digesting = Picture.Coder.Writer.digesting()
            try digesting.write(picture)
            #expect(plain.digest() == digesting.digest())
        }

        @Test func `a drawing is read back only by a coder that knows its kind, and one without a form is not written`() throws {
            let dots: Picture = [.fill(Self.square, .image(Picture.Image(Dots(count: 3), placement: Matrix<3, 3, Double>.identity)))]
            let bytes = try dots.bytes()
            #expect(throws: Picture.Coder.Error.drawing("Coder Tests.Dots")) { try Picture(bytes: bytes) }
            #expect(try Picture(bytes: bytes, drawings: Dots.self) == dots)
            let unwritten: Picture = [.fill(Self.square, .image(Picture.Image(Unwritten(), placement: Matrix<3, 3, Double>.identity)))]
            #expect(throws: Picture.Coder.Error.self) { try unwritten.bytes() }
            var buffer: [Byte] = [Byte(bitPattern: 7)]
            #expect(throws: Picture.Coder.Error.self) { try Picture.Coder().serialize(unwritten, into: &buffer) }
            #expect(buffer.first == Byte(bitPattern: 7))
        }
    }
#endif
