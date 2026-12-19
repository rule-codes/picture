#if Coder
    import Binary
    public import Byte
    import Coder
    public import FIPS_180_4
    public import FIPS_180_4_Digest
    public import Picture
    import Tagged

    extension Picture.Coder {
        @frozen public struct Writer: Sendable {
            public var bytes: [Byte]

            @usableFromInline var hasher: NIST.FIPS.`180`.`4`.SHA256.Hasher?

            @usableFromInline var sources: [Picture.Image.Source: Int] = [:]

            public init(_ bytes: [Byte] = []) {
                self.bytes = bytes
            }
        }
    }

    extension Picture.Coder.Writer {
        static var block: Int { 1 << 16 }

        public static func digesting() -> Self {
            var writer = Self()
            writer.hasher = NIST.FIPS.`180`.`4`.SHA256.Hasher()
            writer.bytes.reserveCapacity(block + 1024)
            return writer
        }

        public consuming func digest() -> NIST.FIPS.`180`.`4`.Digest {
            var hasher = hasher ?? NIST.FIPS.`180`.`4`.SHA256.Hasher()
            hasher.update(bytes)
            return hasher.finalize()
        }

        mutating func take() {
            guard bytes.count >= Self.block, hasher != nil else { return }
            hasher?.update(bytes)
            bytes.removeAll(keepingCapacity: true)
        }
    }

    extension Picture.Coder.Writer {
        public mutating func tag(_ value: UInt8) {
            bytes.append(Byte(bitPattern: value))
            take()
        }

        public mutating func number(_ value: UInt64) {
            value.bytes(into: &bytes, endianness: .little)
            take()
        }

        public mutating func count(_ value: Cardinal) {
            Cardinal.Coder().serialize(value, into: &bytes)
            take()
        }

        public mutating func double(_ value: Double) {
            value.bytes(into: &bytes, endianness: .little)
            take()
        }

        public mutating func float(_ value: Float) {
            value.bytes(into: &bytes, endianness: .little)
            take()
        }

        package mutating func bool(_ value: Bool) {
            value.bytes(into: &bytes)
            take()
        }

        public mutating func text(_ value: Swift.String) {
            Swift.String.Coder.Prefixed().serialize(value, into: &bytes)
            take()
        }

        public mutating func write<Value: Picture.Coder.Coded>(_ value: Value) throws(Picture.Coder.Error) {
            try value.write(into: &self)
        }

        public mutating func write<Value: Picture.Coder.Coded>(_ values: [Value]) throws(Picture.Coder.Error) {
            count(Cardinal(UInt(values.count)))
            for value in values { try value.write(into: &self) }
        }

        public mutating func write<Value: Picture.Coder.Coded>(_ value: Value?) throws(Picture.Coder.Error) {
            guard let value else { return bool(false) }
            bool(true)
            try value.write(into: &self)
        }

        mutating func optional<Value>(_ value: Value?, _ write: (inout Self, Value) throws(Picture.Coder.Error) -> Void) throws(Picture.Coder.Error) {
            guard let value else { return bool(false) }
            bool(true)
            try write(&self, value)
        }
    }

    extension Picture.Coder.Writer {
        public mutating func cardinal(_ value: Cardinal) {
            number(UInt64(Int(clamping: value)))
        }

        mutating func tagged<Tag>(_ value: Tagged<Tag, Double>) {
            value.bytes(into: &bytes, endianness: .little)
            take()
        }

        public mutating func vector<let N: Int>(_ value: Vector<N, Double>) {
            for index in (0..<N) { double(value.components[index]) }
        }

        public mutating func matrix<let Rows: Int, let Columns: Int>(_ value: Matrix<Rows, Columns, Double>) {
            for row in (0..<Rows) {
                for column in (0..<Columns) { double(value.rows[row][column]) }
            }
        }

        public mutating func point(_ value: Picture.Plane.Point<2>) {
            double(value[0])
            double(value[1])
        }

        public mutating func point(_ value: Point::Point<3, Double>) {
            vector(value.coordinates)
        }

        public mutating func color(_ value: Picture.Color) {
            float(value.red)
            float(value.green)
            float(value.blue)
            float(value.alpha)
        }

        public mutating func pixel(_ value: Picture.Pixel) {
            float(value.color.red)
            float(value.color.green)
            float(value.color.blue)
            float(value.alpha)
        }

        public mutating func rectangle(_ value: Picture.Plane.Rectangle) {
            point(value.center)
            double(value.halfExtents[0])
            double(value.halfExtents[1])
        }

        public mutating func rule(_ value: Direction::Direction.Winding.Rule) {
            switch value {
            case .nonzero: tag(0)
            case .evenodd: tag(1)
            }
        }

        public mutating func key(_ value: Threefry.Key) {
            number(value.first)
            number(value.second)
        }
    }

    extension Picture.Coder.Writer {
        public mutating func path(_ value: Picture.Plane.Path) {
            count(Cardinal(UInt(value.subpaths.count)))
            for subpath in value.subpaths {
                point(subpath.start)
                bool(subpath.isClosed)
                count(Cardinal(UInt(subpath.segments.count)))
                for segment in subpath.segments { self.segment(segment) }
            }
        }

        public mutating func segment(_ value: Picture.Plane.Path.Segment) {
            switch value {
            case .line(let line):
                tag(0)
                point(line.start)
                point(line.end)

            case .bezier(let bezier):
                tag(1)
                count(Cardinal(UInt(bezier.controlPoints.count)))
                for control in bezier.controlPoints { point(control) }

            case .arc(let arc):
                tag(2)
                point(arc.center)
                tagged(Picture.Plane.Radius(_unchecked: arc.radius.value))
                tagged(arc.start)
                tagged(arc.end)

            case .ellipticalArc(let arc):
                tag(3)
                point(arc.center)
                tagged(Picture.Plane.Length(_unchecked: arc.semiaxes.major.value))
                tagged(Picture.Plane.Length(_unchecked: arc.semiaxes.minor.value))
                tagged(arc.orientation.angle)
                tagged(arc.start)
                tagged(arc.end)
            }
        }

        public mutating func pen(_ value: Picture.Plane.Path.Stroke) {
            tagged(value.width)
            switch value.join {
            case .miter(let limit):
                tag(0)
                double(limit[0])

            case .round: tag(1)
            case .bevel: tag(2)
            }
            switch value.cap {
            case .butt: tag(0)
            case .round: tag(1)
            case .square: tag(2)
            }
        }

        public mutating func region(_ value: Picture.Plane.Region) {
            switch value {
            case .ball(let circle):
                tag(0)
                point(circle.center)
                tagged(Picture.Plane.Radius(_unchecked: circle.radius.value))

            case .rectangle(let rectangle, let radius):
                tag(1)
                self.rectangle(rectangle)
                double(radius)

            case .superellipse(let superellipse):
                tag(2)
                rectangle(superellipse.rectangle)
                double(superellipse.radius)
                double(superellipse.exponent)

            case .path(let path):
                tag(3)
                self.path(path)

            case .union(let regions, let radius):
                tag(4)
                count(Cardinal(UInt(regions.count)))
                for region in regions { self.region(region) }
                double(radius)
            }
        }
    }

    extension Picture.Coder.Writer {
        public mutating func blend(_ value: W3C.Compositing.BlendMode) {
            text(value.description)
        }

        public mutating func `operator`(_ value: W3C.Compositing.Operator) {
            text(value.description)
        }

        public mutating func raster(_ value: Raster<Picture.Pixel>) {
            cardinal(value.width)
            cardinal(value.height)
            for pixel in value.pixels { self.pixel(pixel) }
        }

        public mutating func sampling(_ value: Raster<Picture.Pixel>.Sampling) {
            switch value {
            case .nearest: tag(0)
            case .bilinear: tag(1)
            }
        }

        public mutating func edge(_ value: Raster<Picture.Pixel>.Edge) {
            switch value {
            case .extend: tag(0)
            case .wrap: tag(1)
            case .mirror: tag(2)

            case .constant(let pixel):
                tag(3)
                self.pixel(pixel)
            }
        }

        public mutating func projection(_ value: Projection<Double>) {
            switch value.kind {
            case .perspective: text("perspective")
            case .orthographic: text("orthographic")
            }
            double(value.left)
            double(value.right)
            double(value.bottom)
            double(value.top)
            double(value.near)
            double(value.far)
            switch value.depth {
            case .symmetric: text("symmetric")
            case .unit: text("unit")
            }
        }

        public mutating func mesh(_ value: Mesh<Point::Point<3, Double>>) {
            count(Cardinal(UInt(value.vertices.count)))
            for vertex in value.vertices { point(vertex) }
            count(Cardinal(UInt(value.faces.count)))
            for face in value.faces {
                count(Cardinal(UInt(face.vertices.count)))
                for index in face.vertices { count(Cardinal(UInt(Int(bitPattern: index)))) }
            }
        }

        public mutating func cauchy(_ value: Refraction.Cauchy<Double>) {
            double(value.index.value)
            double(value.abbe)
        }

        public mutating func studio(_ value: Picture.Studio) {
            vector(value.backdrop.floor)
            vector(value.backdrop.horizon)
            vector(value.backdrop.ceiling)
            double(value.backdrop.band)
            count(Cardinal(UInt(value.lights.count)))
            for light in value.lights {
                vector(light.radiance)
                vector(light.direction.vector)
                vector(light.across.vector)
                vector(light.up.vector)
                double(light.width)
                double(light.height)
                double(light.softness)
                if let bars = light.bars {
                    tag(1)
                    cardinal(bars.columns)
                    cardinal(bars.rows)
                    double(bars.thickness)
                } else {
                    tag(0)
                }
            }
        }
    }
#endif
