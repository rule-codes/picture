import Byte
import Testing

@testable import Picture_Coder

#if Coder
    @Suite struct `Picture.Coder.Reader Tests` {
        typealias Reader = Picture.Coder.Reader
        typealias Writer = Picture.Coder.Writer

        static func reader(_ write: (inout Writer) -> Void = { _ in }) -> Reader {
            var writer = Writer()
            write(&writer)
            return Reader(writer.bytes[...])
        }

        static func refusal<Value>(
            _ read: (inout Reader) throws(Picture.Coder.Error) -> Value,
            writing write: (inout Writer) -> Void
        ) -> Picture.Coder.Error? {
            var reader = reader(write)
            do throws(Picture.Coder.Error) {
                _ = try read(&reader)
                return nil
            } catch {
                return error
            }
        }

        @Test func `a value whose bytes are not all there has ended, and takes none of them`() {
            func ends<Value>(_ size: Int, _ read: (inout Reader) throws(Picture.Coder.Error) -> Value) {
                for count in 0..<size {
                    var reader = Self.reader { for _ in 0..<count { $0.tag(1) } }
                    #expect(throws: Picture.Coder.Error.ended) { () throws(Picture.Coder.Error) in _ = try read(&reader) }
                    #expect(reader.bytes.count == count)
                }
                var whole = Self.reader { for _ in 0...size { $0.tag(0) } }
                #expect(throws: Never.self) { _ = try read(&whole) }
                #expect(whole.bytes.count == 1)
            }
            ends(1) { reader throws(Picture.Coder.Error) in try reader.tag() }
            ends(1) { reader throws(Picture.Coder.Error) in try reader.bool() }
            ends(8) { reader throws(Picture.Coder.Error) in try reader.number() }
            ends(8) { reader throws(Picture.Coder.Error) in try reader.count() }
            ends(8) { reader throws(Picture.Coder.Error) in try reader.cardinal() }
            ends(8) { reader throws(Picture.Coder.Error) in try reader.double() }
            ends(8) { reader throws(Picture.Coder.Error) in try reader.tagged() as Picture.Plane.Length }
            ends(8) { reader throws(Picture.Coder.Error) in try reader.text() }
            ends(4) { reader throws(Picture.Coder.Error) in try reader.float() }
        }

        @Test func `a count that the bytes behind it cannot fill is refused`() {
            let refused = Picture.Coder.Error.invalid("count")
            #expect(
                Self.refusal { reader throws(Picture.Coder.Error) in
                    try reader.count()
                } writing: {
                    $0.number(1)
                } == refused
            )
            #expect(
                Self.refusal { reader throws(Picture.Coder.Error) in
                    try reader.text()
                } writing: {
                    $0.number(3)
                    $0.tag(0x41)
                } == refused
            )
            #expect(
                Self.refusal { reader throws(Picture.Coder.Error) in
                    try reader.array(Picture.Color.self)
                } writing: {
                    $0.number(.max)
                } == refused
            )
            #expect(
                Self.refusal { reader throws(Picture.Coder.Error) in
                    try reader.many(least: 4) { reader throws(Picture.Coder.Error) in try reader.float() }
                } writing: {
                    $0.number(2)
                    $0.float(1)
                    $0.tag(0)
                } == refused
            )
            #expect(
                Self.refusal { reader throws(Picture.Coder.Error) in
                    try reader.many(least: 4) { reader throws(Picture.Coder.Error) in try reader.float() }
                } writing: {
                    $0.number(2)
                    $0.float(1)
                    $0.float(2)
                } == nil
            )
            var none = Self.reader { $0.number(0) }
            #expect(throws: Never.self) { try none.count(least: 0) }
            #expect(
                Self.refusal { reader throws(Picture.Coder.Error) in
                    try reader.text()
                } writing: {
                    $0.number(1)
                    $0.tag(0xFF)
                } == .invalid("UTF-8 text")
            )
        }

        @Test func `a case that no form has is refused by its number and its type`() throws {
            func unknown<Value>(_ type: Swift.String, after write: (inout Writer) -> Void = { _ in }, reading read: (inout Reader) throws(Picture.Coder.Error) -> Value) {
                #expect(
                    Self.refusal(read) {
                        write(&$0)
                        $0.tag(99)
                    } == .unknown(case: 99, of: type)
                )
            }
            unknown("Bool") { reader throws(Picture.Coder.Error) in try reader.bool() }
            unknown("Optional") { reader throws(Picture.Coder.Error) in try reader.optional(Picture.Color.self) }
            unknown("Winding.Rule") { reader throws(Picture.Coder.Error) in try reader.rule() }
            unknown("Path.Segment") { reader throws(Picture.Coder.Error) in try reader.segment() }
            unknown("Path.Stroke.Join") {
                $0.double(1)
            } reading: { reader throws(Picture.Coder.Error) in
                try reader.pen()
            }
            unknown("Path.Stroke.Cap") {
                $0.double(1)
                $0.tag(1)
            } reading: { reader throws(Picture.Coder.Error) in
                try reader.pen()
            }
            unknown("Region") { reader throws(Picture.Coder.Error) in try reader.region() }
            unknown("Raster.Sampling") { reader throws(Picture.Coder.Error) in try reader.sampling() }
            unknown("Raster.Edge") { reader throws(Picture.Coder.Error) in try reader.edge() }
            unknown("Picture.Effect") { reader throws(Picture.Coder.Error) in try reader.read(Picture.Effect.self) }
            unknown("Picture.Glass.Surface") { reader throws(Picture.Coder.Error) in try reader.read(Picture.Glass.self) }
            unknown("Picture.Image") { reader throws(Picture.Coder.Error) in try reader.read(Picture.Image.self) }
            unknown("Picture.Paint") { reader throws(Picture.Coder.Error) in try reader.read(Picture.Paint.self) }
            unknown("Picture.Sprites.Profile") {
                $0.number(0)
            } reading: { reader throws(Picture.Coder.Error) in
                try reader.read(Picture.Sprites.self)
            }
            unknown("Picture.Scene.Material") {
                $0.number(0)
                $0.number(0)
                $0.matrix(Matrix<4, 4, Double>.identity)
            } reading: { reader throws(Picture.Coder.Error) in
                try reader.read(Picture.Scene.Model.self)
            }
        }

        @Test func `numbers that make no shape are refused with what is wrong`() {
            func refused<Value>(_ why: Swift.String, _ read: (inout Reader) throws(Picture.Coder.Error) -> Value, writing write: (inout Writer) -> Void) {
                #expect(Self.refusal(read, writing: write) == .invalid(why))
            }
            let segment = { (reader: inout Reader) throws(Picture.Coder.Error) in try reader.segment() }
            func doubles(_ values: [Double]) -> (inout Writer) -> Void { { for value in values { $0.double(value) } } }
            refused("Path.Segment: a Bézier curve with no control points", segment) {
                $0.tag(1)
                $0.number(0)
            }
            refused("Path.Segment: an arc with a negative radius or no finite sweep", segment) {
                $0.tag(2)
                doubles([0, 0, -1, 0, 1])(&$0)
            }
            refused("Path.Segment: an elliptical arc with a negative semiaxis", segment) {
                $0.tag(3)
                doubles([0, 0, 2, -1, 0, 0, 1])(&$0)
            }
            refused("Path.Segment: an elliptical arc with no finite sweep", segment) {
                $0.tag(3)
                doubles([0, 0, 2, 1, 0, 0, .infinity])(&$0)
            }
            refused("Region: a ball with a negative radius") { reader throws(Picture.Coder.Error) in
                try reader.region()
            } writing: {
                $0.tag(0)
                doubles([0, 0, -1])(&$0)
            }
            refused("Unit vector") { reader throws(Picture.Coder.Error) in
                try reader.unit()
            } writing: {
                doubles([0, 0, 0])(&$0)
            }
            refused("BlendMode") { reader throws(Picture.Coder.Error) in
                try reader.blend()
            } writing: {
                $0.text("none")
            }
            refused("Operator") { reader throws(Picture.Coder.Error) in
                try reader.operator()
            } writing: {
                $0.text("none")
            }
            refused("Projection.Kind") { reader throws(Picture.Coder.Error) in
                try reader.projection()
            } writing: {
                $0.text("none")
            }
            refused("Projection.Depth") { reader throws(Picture.Coder.Error) in
                try reader.projection()
            } writing: {
                $0.text("perspective")
                doubles([-1, 1, -1, 1, 1, 9])(&$0)
                $0.text("none")
            }
            refused("Projection") { reader throws(Picture.Coder.Error) in
                try reader.projection()
            } writing: {
                $0.text("perspective")
                doubles([1, 1, -1, 1, 1, 9])(&$0)
                $0.text("unit")
            }
        }

        @Test func `a mesh whose faces name no vertex, or have too few, is refused`() {
            func mesh(_ faces: [[UInt64]]) -> Picture.Coder.Error? {
                Self.refusal { reader throws(Picture.Coder.Error) in
                    try reader.mesh()
                } writing: { writer in
                    writer.number(3)
                    for _ in 0..<9 { writer.double(0) }
                    writer.number(UInt64(faces.count))
                    for face in faces {
                        writer.number(UInt64(face.count))
                        for index in face { writer.number(index) }
                    }
                }
            }
            #expect(mesh([[0, 1, 2]]) == nil)
            #expect(mesh([[0, 1]]) == .invalid("Mesh face"))
            #expect(mesh([[0, 1, 3]]) == .invalid("Mesh"))
            #expect(mesh([[0, 1, .max]]) == .invalid("Mesh"))
        }

        @Test func `a raster has as many pixels as its sides say and the bytes hold`() throws {
            func raster(_ width: UInt64, _ height: UInt64, pixels: Int) -> Picture.Coder.Error? {
                Self.refusal { reader throws(Picture.Coder.Error) in
                    try reader.raster()
                } writing: { writer in
                    writer.number(width)
                    writer.number(height)
                    for _ in 0..<pixels { writer.pixel(.transparent) }
                }
            }
            #expect(raster(2, 3, pixels: 6) == nil)
            #expect(raster(0, 5, pixels: 0) == nil)
            #expect(raster(2, 3, pixels: 5) == .invalid("Raster size"))
            #expect(raster(1 << 40, 1 << 40, pixels: 1) == .invalid("Raster size"))
            #expect(raster(.max, 0, pixels: 0) == .invalid("Raster"))
        }

        @Test func `an image names a drawing that was written before it`() {
            #expect(
                Self.refusal { reader throws(Picture.Coder.Error) in
                    try reader.read(Picture.Image.self)
                } writing: {
                    $0.tag(2)
                    $0.number(0)
                } == .invalid("drawing's place")
            )
        }

        @Test func `each edge, sampling and projection is read back as it was written`() throws {
            let edges: [Raster<Picture.Pixel>.Edge] = [.extend, .wrap, .mirror, .constant(Picture.Color.white.pixel)]
            for edge in edges {
                var reader = Self.reader { $0.edge(edge) }
                #expect(try reader.edge() == edge)
            }
            for sampling in [Raster<Picture.Pixel>.Sampling.nearest, .bilinear] {
                var reader = Self.reader { $0.sampling(sampling) }
                #expect(try reader.sampling() == sampling)
            }
            for kind in [Projection<Double>.Kind.perspective, .orthographic] {
                for depth in [Projection<Double>.Depth.symmetric, .unit] {
                    let projection = try Projection<Double>(kind, left: -1, right: 2, bottom: -3, top: 4, near: 1, far: 9, depth: depth)
                    var reader = Self.reader { $0.projection(projection) }
                    #expect(try reader.projection() == projection)
                    #expect(reader.bytes.isEmpty)
                }
            }
        }

        @Test func `the coder and a part's coder read the drawings they were given`() throws {
            let image = Picture.Image(`Coder Tests`.Dots(count: 3), placement: Matrix<3, 3, Double>.identity)
            let picture: Picture = [.fill(`Coder Tests`.square, .image(image))]
            let whole = Picture.Coder(drawings: `Coder Tests`.Dots.self)
            var buffer: [Byte] = []
            try whole.serialize(picture, into: &buffer)
            var input = buffer[...]
            #expect(try whole.parse(&input) == picture)
            let part = Picture.Coder.Part<Picture.Image>(drawings: `Coder Tests`.Dots.self)
            var bytes: [Byte] = []
            try part.serialize(image, into: &bytes)
            var rest = bytes[...]
            #expect(try part.parse(&rest) == image)
        }
    }
#endif
