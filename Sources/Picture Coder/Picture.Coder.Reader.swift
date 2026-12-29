#if Coder
    import Binary
    public import Byte
    import Coder
    public import Picture
    import Tagged

    extension Picture.Coder {
        @frozen public struct Reader: Sendable {
            public var bytes: ArraySlice<Byte>

            var drawings: [Swift.String: any Drawing.Type] = [Picture.Image.Part.kind: Picture.Image.Part.self]

            var sources: [Picture.Image.Source] = []

            public init<each Kind: Drawing>(_ bytes: ArraySlice<Byte>, drawings: repeat (each Kind).Type) {
                self.bytes = bytes
                for drawing in repeat each drawings { self.drawings[drawing.kind] = drawing }
            }
        }
    }

    extension Picture.Coder.Reader {
        public mutating func tag() throws(Picture.Coder.Error) -> UInt8 {
            guard let first = bytes.first else { throw .ended }
            bytes.removeFirst()
            return UInt8(bitPattern: first)
        }

        public mutating func number() throws(Picture.Coder.Error) -> UInt64 {
            guard bytes.count >= 8, let value = UInt64(bytes: bytes.prefix(8), endianness: .little) else { throw .ended }
            bytes.removeFirst(8)
            return value
        }

        public mutating func count(least: Cardinal = 1) throws(Picture.Coder.Error) -> Cardinal {
            do throws(Cardinal.Coder.Error) {
                return try Cardinal.Coder(least: Swift.max(least, 1)).parse(&bytes)
            } catch {
                switch error {
                case .ended: throw .ended
                case .exceeds: throw .invalid("count")
                }
            }
        }

        @inline(__always)
        public mutating func double() throws(Picture.Coder.Error) -> Double {
            guard bytes.count >= 8, let value = Double(bytes: bytes.prefix(8), endianness: .little) else { throw .ended }
            bytes.removeFirst(8)
            return value
        }

        @inline(__always)
        public mutating func float() throws(Picture.Coder.Error) -> Float {
            guard bytes.count >= 4, let value = Float(bytes: bytes.prefix(4), endianness: .little) else { throw .ended }
            bytes.removeFirst(4)
            return value
        }

        public mutating func bool() throws(Picture.Coder.Error) -> Bool {
            let byte = try tag()
            guard let value = Bool(bytes: CollectionOfOne(Byte(bitPattern: byte))) else { throw .unknown(case: byte, of: "Bool") }
            return value
        }

        public mutating func text() throws(Picture.Coder.Error) -> Swift.String {
            do throws(Swift.String.Coder.Prefixed.Error) {
                return try Swift.String.Coder.Prefixed().parse(&bytes)
            } catch {
                switch error {
                case .count(.ended): throw .ended
                case .count(.exceeds): throw .invalid("count")
                case .invalid: throw .invalid("UTF-8 text")
                }
            }
        }

        public mutating func read<Value: Picture.Coder.Coded>(_ type: Value.Type = Value.self) throws(Picture.Coder.Error) -> Value {
            try Value(from: &self)
        }

        public mutating func array<Value: Picture.Coder.Coded>(_ type: Value.Type = Value.self) throws(Picture.Coder.Error) -> [Value] {
            let count = Int(clamping: try count())
            var values: [Value] = []
            values.reserveCapacity(count)
            for _ in 0..<count { values.append(try Value(from: &self)) }
            return values
        }

        public mutating func optional<Value: Picture.Coder.Coded>(_ type: Value.Type = Value.self) throws(Picture.Coder.Error) -> Value? {
            try optional { (reader: inout Self) throws(Picture.Coder.Error) in try Value(from: &reader) }
        }

        mutating func optional<Value>(_ read: (inout Self) throws(Picture.Coder.Error) -> Value) throws(Picture.Coder.Error) -> Value? {
            switch try tag() {
            case 0: return nil
            case 1: return try read(&self)
            case let other: throw .unknown(case: other, of: "Optional")
            }
        }

        mutating func many<Value>(least: Cardinal = 1, _ read: (inout Self) throws(Picture.Coder.Error) -> Value) throws(Picture.Coder.Error) -> [Value] {
            let count = Int(clamping: try count(least: least))
            var values: [Value] = []
            values.reserveCapacity(count)
            for _ in 0..<count { values.append(try read(&self)) }
            return values
        }
    }

    extension Picture.Coder.Reader {
        public mutating func cardinal() throws(Picture.Coder.Error) -> Cardinal {
            guard bytes.count >= 8 else { throw .ended }
            guard let value = Cardinal(bytes: bytes.prefix(8), endianness: .little) else { throw .invalid("Cardinal") }
            bytes.removeFirst(8)
            return value
        }

        mutating func tagged<Tag>(_ type: Tagged<Tag, Double>.Type = Tagged<Tag, Double>.self) throws(Picture.Coder.Error) -> Tagged<Tag, Double> {
            guard bytes.count >= 8, let value = Tagged<Tag, Double>(bytes: bytes.prefix(8), endianness: .little) else { throw .ended }
            bytes.removeFirst(8)
            return value
        }

        public mutating func vector<let N: Int>(_ type: Vector<N, Double>.Type = Vector<N, Double>.self) throws(Picture.Coder.Error) -> Vector<N, Double> {
            var components = InlineArray<N, Double>(repeating: 0)
            for index in components.indices { components[index] = try double() }
            return Vector(components)
        }

        public mutating func matrix<let Rows: Int, let Columns: Int>(
            _ type: Matrix<Rows, Columns, Double>.Type = Matrix<Rows, Columns, Double>.self
        ) throws(Picture.Coder.Error) -> Matrix<Rows, Columns, Double> {
            var matrix = Matrix<Rows, Columns, Double>(rows: InlineArray(repeating: InlineArray(repeating: 0)))
            for row in matrix.rows.indices {
                var entries = InlineArray<Columns, Double>(repeating: 0)
                for column in entries.indices { entries[column] = try double() }
                matrix.rows[row] = entries
            }
            return matrix
        }

        public mutating func point() throws(Picture.Coder.Error) -> Picture.Plane.Point<2> {
            let x = try double()
            let y = try double()
            return Picture.Plane.Point<2>([x, y])
        }

        public mutating func point3() throws(Picture.Coder.Error) -> Point::Point<3, Double> {
            Point::Point(coordinates: try vector())
        }

        public mutating func color() throws(Picture.Coder.Error) -> Picture.Color {
            let (red, green, blue, alpha) = (try float(), try float(), try float(), try float())
            return Picture.Color(red: red, green: green, blue: blue, alpha: alpha)
        }

        @inline(__always)
        public mutating func pixel() throws(Picture.Coder.Error) -> Picture.Pixel {
            let (red, green, blue, alpha) = (try float(), try float(), try float(), try float())
            return Picture.Pixel(color: .init(red: red, green: green, blue: blue), alpha: alpha)
        }

        public mutating func rectangle() throws(Picture.Coder.Error) -> Picture.Plane.Rectangle {
            let center = try point()
            let (across, down) = (try double(), try double())
            return Picture.Plane.Rectangle(center: center, halfExtents: .init([across, down]))
        }

        public mutating func rule() throws(Picture.Coder.Error) -> Direction::Direction.Winding.Rule {
            switch try tag() {
            case 0: .nonzero
            case 1: .evenodd
            case let other: throw .unknown(case: other, of: "Winding.Rule")
            }
        }

        public mutating func key() throws(Picture.Coder.Error) -> Threefry.Key {
            let first = try number()
            return Threefry.Key(first, try number())
        }
    }

    extension Picture.Coder.Reader {
        public mutating func path() throws(Picture.Coder.Error) -> Picture.Plane.Path {
            let subpaths = try many(least: 25) { (reader: inout Self) throws(Picture.Coder.Error) in
                let start = try reader.point()
                let closed = try reader.bool()
                let segments = try reader.many(least: 9) { (reader: inout Self) throws(Picture.Coder.Error) in try reader.segment() }
                return Picture.Plane.Path.Subpath(start: start, segments: segments, isClosed: closed)
            }
            return Picture.Plane.Path(subpaths: subpaths)
        }

        public mutating func segment() throws(Picture.Coder.Error) -> Picture.Plane.Path.Segment {
            switch try tag() {
            case 0:
                let start = try point()
                return .line(.init(start: start, end: try point()))

            case 1:
                let controls = try many(least: 16) { (reader: inout Self) throws(Picture.Coder.Error) in try reader.point() }
                do throws(Picture.Plane.Bezier.Error) {
                    return .bezier(try .init(controlPoints: controls))
                } catch {
                    throw .invalid("Path.Segment: a Bézier curve with no control points")
                }

            case 2:
                let center = try point()
                let radius: Picture.Plane.Radius = try tagged()
                let start: Angle.Radian.Value<Double> = try tagged()
                let end: Angle.Radian.Value<Double> = try tagged()
                guard let arc = Picture.Plane.Arc(center: center, radius: radius, start: start, end: end) else {
                    throw .invalid("Path.Segment: an arc with a negative radius or no finite sweep")
                }
                return .arc(arc)

            case 3:
                let center = try point()
                let major: Picture.Plane.Length = try tagged()
                let minor: Picture.Plane.Length = try tagged()
                let orientation: Angle.Radian.Value<Double> = try tagged()
                let start: Angle.Radian.Value<Double> = try tagged()
                let end: Angle.Radian.Value<Double> = try tagged()
                let semiaxes: Picture.Plane.Ellipse.Semiaxes
                do throws(Magnitude<Double>.Error) {
                    semiaxes = try .init(major: major.underlying, minor: minor.underlying)
                } catch {
                    throw .invalid("Path.Segment: an elliptical arc with a negative semiaxis")
                }
                guard
                    let arc = Picture.Plane.Ellipse.Arc(
                        center: center,
                        semiaxes: semiaxes,
                        orientation: orientation,
                        start: start,
                        end: end
                    )
                else {
                    throw .invalid("Path.Segment: an elliptical arc with no finite sweep")
                }
                return .ellipticalArc(arc)

            case let other:
                throw .unknown(case: other, of: "Path.Segment")
            }
        }

        public mutating func pen() throws(Picture.Coder.Error) -> Picture.Plane.Path.Stroke {
            let width: Picture.Plane.Length = try tagged()
            let join: Picture.Plane.Path.Stroke.Join
            switch try tag() {
            case 0: join = .miter(limit: Scale([try double()]))
            case 1: join = .round
            case 2: join = .bevel
            case let other: throw .unknown(case: other, of: "Path.Stroke.Join")
            }
            let cap: Picture.Plane.Path.Stroke.Cap
            switch try tag() {
            case 0: cap = .butt
            case 1: cap = .round
            case 2: cap = .square
            case let other: throw .unknown(case: other, of: "Path.Stroke.Cap")
            }
            return Picture.Plane.Path.Stroke(width: width, join: join, cap: cap)
        }

        public mutating func region() throws(Picture.Coder.Error) -> Picture.Plane.Region {
            switch try tag() {
            case 0:
                let center = try point()
                let radius: Picture.Plane.Radius = try tagged()
                do throws(Magnitude<Double>.Error) {
                    return .ball(try .init(center: center, radius: radius))
                } catch {
                    throw .invalid("Region: a ball with a negative radius")
                }

            case 1:
                let rectangle = try rectangle()
                return .rectangle(rectangle, radius: try double())

            case 2:
                let rectangle = try rectangle()
                let radius = try double()
                return .superellipse(.init(rectangle, radius: radius, exponent: try double()))

            case 3:
                return .path(try path())

            case 4:
                let regions = try many { (reader: inout Self) throws(Picture.Coder.Error) in try reader.region() }
                return .union(regions, radius: try double())

            case let other:
                throw .unknown(case: other, of: "Region")
            }
        }
    }

    extension Picture.Coder.Reader {
        public mutating func blend() throws(Picture.Coder.Error) -> W3C.Compositing.BlendMode {
            guard let mode = W3C.Compositing.BlendMode(rawValue: try text()) else { throw .invalid("BlendMode") }
            return mode
        }

        public mutating func `operator`() throws(Picture.Coder.Error) -> W3C.Compositing.Operator {
            guard let value = W3C.Compositing.Operator(rawValue: try text()) else { throw .invalid("Operator") }
            return value
        }

        public mutating func raster() throws(Picture.Coder.Error) -> Raster<Picture.Pixel> {
            let width = try cardinal()
            let height = try cardinal()
            let (count, overflow) = Int(clamping: width).magnitude.multipliedReportingOverflow(by: Int(clamping: height).magnitude)
            guard !overflow, count <= bytes.count / 16 else { throw .invalid("Raster size") }
            var pixels: [Picture.Pixel] = []
            let whole = Int(clamping: count)
            pixels.reserveCapacity(whole)
            for _ in 0..<whole { pixels.append(try pixel()) }
            do throws(Raster<Picture.Pixel>.Error) {
                return try Raster(width: width, height: height, pixels: pixels)
            } catch {
                throw .invalid("Raster")
            }
        }

        public mutating func sampling() throws(Picture.Coder.Error) -> Raster<Picture.Pixel>.Sampling {
            switch try tag() {
            case 0: .nearest
            case 1: .bilinear
            case let other: throw .unknown(case: other, of: "Raster.Sampling")
            }
        }

        public mutating func edge() throws(Picture.Coder.Error) -> Raster<Picture.Pixel>.Edge {
            switch try tag() {
            case 0: return .extend
            case 1: return .wrap
            case 2: return .mirror
            case 3: return .constant(try pixel())
            case let other: throw .unknown(case: other, of: "Raster.Edge")
            }
        }

        public mutating func projection() throws(Picture.Coder.Error) -> Projection<Double> {
            guard let kind = Projection<Double>.Kind(rawValue: try text()) else { throw .invalid("Projection.Kind") }
            let (left, right, bottom, top, near, far) = (try double(), try double(), try double(), try double(), try double(), try double())
            guard let depth = Projection<Double>.Depth(rawValue: try text()) else { throw .invalid("Projection.Depth") }
            do throws(Projection<Double>.Error) {
                return try Projection(kind, left: left, right: right, bottom: bottom, top: top, near: near, far: far, depth: depth)
            } catch {
                throw .invalid("Projection")
            }
        }

        public mutating func mesh() throws(Picture.Coder.Error) -> Mesh<Point::Point<3, Double>> {
            let vertices = try many(least: 24) { (reader: inout Self) throws(Picture.Coder.Error) in try reader.point3() }
            let faces = try many(least: 8) { (reader: inout Self) throws(Picture.Coder.Error) -> Polygon<Index<Point::Point<3, Double>>> in
                let indices = try reader.many(least: 8) { (reader: inout Self) throws(Picture.Coder.Error) in
                    Index<Point::Point<3, Double>>(_unchecked: Ordinal(try reader.cardinal()))
                }
                do throws(Polygon<Index<Point::Point<3, Double>>>.Error) {
                    return try Polygon(vertices: indices)
                } catch {
                    throw .invalid("Mesh face")
                }
            }
            do throws(Mesh<Point::Point<3, Double>>.Error) {
                return try Mesh(vertices: vertices, faces: faces)
            } catch {
                throw .invalid("Mesh")
            }
        }

        public mutating func cauchy() throws(Picture.Coder.Error) -> Refraction.Cauchy<Double> {
            let index = try double()
            return Refraction.Cauchy(index: Refraction.Index(index), abbe: try double())
        }

        public mutating func unit() throws(Picture.Coder.Error) -> Vector<3, Double>.Unit {
            let read: Vector<3, Double> = try vector()
            do throws(Vector<3, Double>.Error) {
                return try read.unit
            } catch {
                throw .invalid("Unit vector")
            }
        }

        public mutating func studio() throws(Picture.Coder.Error) -> Picture.Studio {
            let backdrop = Picture.Studio.Backdrop(floor: try vector(), horizon: try vector(), ceiling: try vector(), band: try double())
            let lights = try many(least: 97) { (reader: inout Self) throws(Picture.Coder.Error) -> Picture.Studio.Light in
                let radiance: Vector<3, Double> = try reader.vector()
                let direction = try reader.unit()
                let across = try reader.unit()
                let up = try reader.unit()
                let width = try reader.double()
                let height = try reader.double()
                let softness = try reader.double()
                let bars = try reader.optional { (reader: inout Self) throws(Picture.Coder.Error) in
                    let columns = try reader.cardinal()
                    let rows = try reader.cardinal()
                    return Picture.Studio.Light.Bars(columns: columns, rows: rows, thickness: try reader.double())
                }
                return Picture.Studio.Light(
                    radiance: radiance,
                    direction: direction,
                    across: across,
                    up: up,
                    width: width,
                    height: height,
                    softness: softness,
                    bars: bars
                )
            }
            return Picture.Studio(backdrop: backdrop, lights: lights)
        }
    }
#endif
