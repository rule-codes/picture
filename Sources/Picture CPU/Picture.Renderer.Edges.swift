#if CPU
    package import Picture
    import Numeric
    import Standard_Library_Extensions

    extension Picture.Renderer {
        package struct Edges: Sendable {
            package var ends: [SIMD4<Float>]
            package var evenOdd: Bool
            package var offsets: [Int32] = []
            package var indices: [Int32] = []
        }
    }

    extension Picture.Renderer.Edges {
        package func binned(rows: Int) throws(Picture.Renderer.Error) -> Self {
            let rows = Swift.max(rows, 0)
            guard rows < Int(Int32.max), Int32(exactly: ends.count) != nil else { throw .unsupported }
            var spans: [Range<Int>] = []
            spans.reserveCapacity(ends.count)
            var total = 0
            for end in ends {
                let low = Double(Swift.min(end.y, end.w))
                let high = Double(Swift.max(end.y, end.w))
                let below = high > low ? Swift.max(Self.row(high.rounded(.up)), 0) : 0
                let span = (0..<rows).prefix(below).dropFirst(Swift.max(Self.row(low.rounded(.down)), 0))
                spans.append(span)
                total &+= span.count
            }
            guard let total = Int32(exactly: total) else { throw .unsupported }
            var counts = [Int32](repeating: 0, count: rows + 1)
            for span in spans {
                for row in span where (0..<counts.count).contains(row) { counts[row] &+= 1 }
            }
            var filled: Int32 = 0
            let offsets = counts.map { count in
                defer { filled &+= count }
                return filled
            }
            var next = offsets
            var indices = [Int32](repeating: 0, count: Int(total.magnitude))
            for (index, span) in spans.enumerated() {
                let number = Int32(clamping: index)
                for row in span where (0..<next.count).contains(row) {
                    let place = Int(next[row])
                    if (0..<indices.count).contains(place) { indices[place] = number }
                    next[row] &+= 1
                }
            }
            var binned = self
            binned.offsets = offsets
            binned.indices = indices
            return binned
        }

        private static func row(_ edge: Double) -> Int { Int(Int32(exactly: edge) ?? (edge < 0 ? .min : .max)) }
    }

    extension Picture.Renderer.Edges {
        package typealias Rings = [[(x: Double, y: Double)]]

        typealias Polygon = [(x: Double, y: Double)]

        package init(_ rings: Rings, under transform: Picture.Transform? = nil, evenOdd: Bool, in area: Picture.Renderer.CPU.Box) {
            var ends: [SIMD4<Float>] = []
            ends.reserveCapacity(rings.reduce(0) { $0 &+ $1.count })
            let map = transform.map { t in (t[0, 0], t[0, 1], t[0, 2], t[1, 0], t[1, 1], t[1, 2]) }
            func mapped(_ p: (x: Double, y: Double)) -> (x: Double, y: Double) {
                guard let t = map else { return p }
                return (x: t.0 * p.x + t.1 * p.y + t.2, y: t.3 * p.x + t.4 * p.y + t.5)
            }
            for ring in rings {
                guard ring.count > 1, let head = ring.first else { continue }
                let first = mapped(head)
                var start = first
                for point in ring.dropFirst() {
                    let end = mapped(point)
                    Self.add(start, end, in: area, to: &ends)
                    start = end
                }
                Self.add(start, first, in: area, to: &ends)
            }
            self.init(ends: ends, evenOdd: evenOdd)
        }

        package static func tolerance(_ transform: Picture.Transform) -> Double {
            let stretch = Picture.Renderer.CPU.stretch(transform)
            guard stretch > 0x1p-40, stretch < 0x1p40 else { return Picture.Renderer.CPU.tolerance / Swift.max(stretch, 1) }
            let quarter = 1.189_207_115_002_721
            var rounded = 1.0
            while rounded < stretch { rounded *= quarter }
            while rounded / quarter >= stretch { rounded /= quarter }
            return Picture.Renderer.CPU.tolerance / Swift.max(rounded, stretch)
        }

        package static func filling(_ path: Picture.Plane.Path) throws(Picture.Renderer.Error) -> Rings {
            let flat: Picture.Plane.Path
            do throws(Picture.Plane.Path.Error) {
                flat = try path.flattened(tolerance: .quantized(Picture.Renderer.CPU.tolerance))
            } catch {
                throw .path(error)
            }
            return flat.subpaths.map { Self.points(of: $0) }.filter { $0.count > 1 }
        }

        package static func stroking(
            _ path: Picture.Plane.Path,
            with pen: Picture.Plane.Path.Stroke,
            tolerance: Double
        ) throws(Picture.Renderer.Error) -> Rings? {
            let half = pen.width.underlying / 2
            guard half > 0, half.isFinite else { return nil }
            var polygons: [Polygon] = []
            for subpath in path.subpaths {
                var points: [(x: Double, y: Double)] = []
                var smooth: Set<Int> = []
                for (point, within) in try Self.vertices(of: subpath, tolerance: tolerance) where points.last.map({ !Self.same($0, point) }) ?? true {
                    if within { smooth.insert(points.count) }
                    points.append(point)
                }
                if subpath.isClosed, points.count > 1, let first = points.first, let last = points.last, Self.same(first, last) { points.removeLast() }
                guard points.count > 1 else {
                    if pen.cap == .butt { continue }
                    guard pen.cap == .round, let dot = points.first else { return nil }
                    add(circle(at: dot, radius: half, tolerance: tolerance), to: &polygons)
                    continue
                }
                guard Self.stroke(points, smooth, closed: subpath.isClosed, half: half, pen: pen, tolerance: tolerance, into: &polygons) else { return nil }
            }
            return polygons
        }

        static func same(_ a: (x: Double, y: Double), _ b: (x: Double, y: Double)) -> Bool {
            let scale = Swift.max(1, a.x.magnitude, a.y.magnitude, b.x.magnitude, b.y.magnitude)
            return (a.x - b.x).magnitude <= 1e-9 * scale && (a.y - b.y).magnitude <= 1e-9 * scale
        }

        static func vertices(
            of subpath: Picture.Plane.Path.Subpath,
            tolerance: Double
        ) throws(Picture.Renderer.Error) -> [(point: (x: Double, y: Double), smooth: Bool)] {
            var vertices: [(point: (x: Double, y: Double), smooth: Bool)] = [((subpath.start[0], subpath.start[1]), false)]
            for segment in subpath.segments {
                guard let start = segment.start else { continue }
                if case .line(let line) = segment {
                    vertices.append(((line.start[0], line.start[1]), false))
                    vertices.append(((line.end[0], line.end[1]), false))
                    continue
                }
                let flat: Picture.Plane.Path
                do throws(Picture.Plane.Path.Error) {
                    flat = try Picture.Plane.Path(subpaths: [.init(start: start, segments: [segment], isClosed: false)]).flattened(tolerance: .quantized(tolerance))
                } catch {
                    throw .path(error)
                }
                for piece in flat.subpaths {
                    let points = points(of: piece)
                    for (index, point) in points.enumerated() { vertices.append((point, index > 0 && index + 1 < points.count)) }
                }
            }
            return vertices
        }

        static func points(of subpath: Picture.Plane.Path.Subpath) -> [(x: Double, y: Double)] {
            var points: [(x: Double, y: Double)] = [(subpath.start[0], subpath.start[1])]
            for segment in subpath.segments {
                guard case .line(let line) = segment else { continue }
                points.append((line.end[0], line.end[1]))
            }
            return points
        }

        package static func add(_ start: (x: Double, y: Double), _ end: (x: Double, y: Double), in area: Picture.Renderer.CPU.Box, to ends: inout [SIMD4<Float>]) {
            guard start.y != end.y else { return }
            let left = Double(area.left)
            let top = Double(area.top)
            ends.append(SIMD4(Float(start.x - left), Float(start.y - top), Float(end.x - left), Float(end.y - top)))
        }

        static func stroke(
            _ points: [(x: Double, y: Double)],
            _ smooth: Set<Int>,
            closed: Bool,
            half: Double,
            pen: Picture.Plane.Path.Stroke,
            tolerance: Double,
            into polygons: inout [Polygon]
        ) -> Bool {
            let sides = Self.sides(of: points, closed: closed, half: half)
            let joints = Self.joints(sides, closed: closed)
            var inner: [Int: (x: Double, y: Double)] = [:]
            for (before, after) in joints {
                let (first, second) = (before.normal, after.normal)
                let sum = (first.x + second.x, first.y + second.y)
                let square = sum.0 * sum.0 + sum.1 * sum.1
                guard square > 1e-12 * half * half else { return false }
                let side: Double = first.x * second.y - first.y * second.x > 0 ? -1 : 1
                let reach = 2 * half * half / square
                inner[after.start.vertex] = (after.start.point.x - side * sum.0 * reach, after.start.point.y - side * sum.1 * reach)
            }
            func into(_ end: Side.End, along side: Side) -> Double {
                guard let crossing = inner[end.vertex] else { return 0 }
                let (a, b) = (side.start.point, side.end.point)
                return ((crossing.x - end.point.x) * (b.x - a.x) / side.length + (crossing.y - end.point.y) * (b.y - a.y) / side.length).magnitude
            }
            for side in sides {
                while into(side.start, along: side) + into(side.end, along: side) > side.length {
                    if into(side.start, along: side) >= into(side.end, along: side) { inner[side.start.vertex] = nil } else { inner[side.end.vertex] = nil }
                }
            }
            var bands: [Polygon] = []
            bands.reserveCapacity(sides.count)
            for side in sides {
                let (a, b, n) = (side.start.point, side.end.point, side.normal)
                let along: (Double, Double) = ((b.x - a.x) / side.length, (b.y - a.y) / side.length)
                func corners(at end: Side.End) -> (left: (x: Double, y: Double), right: (x: Double, y: Double), into: Double) {
                    let point = end.point
                    guard let crossing = inner[end.vertex] else {
                        return ((point.x + n.x, point.y + n.y), (point.x - n.x, point.y - n.y), 0)
                    }
                    let dx: Double = crossing.x - point.x
                    let dy: Double = crossing.y - point.y
                    let into: Double = (dx * along.0 + dy * along.1).magnitude
                    let left: (x: Double, y: Double) = (point.x + n.x, point.y + n.y)
                    let right: (x: Double, y: Double) = (point.x - n.x, point.y - n.y)
                    if dx * n.x + dy * n.y > 0 { return (crossing, right, into) }
                    return (left, crossing, into)
                }
                let head = corners(at: side.start)
                let tail = corners(at: side.end)
                let band: Polygon = [head.left, tail.left, b, tail.right, head.right, a]
                bands.append(band)
                add(band, to: &polygons)
            }
            for (joint, band) in zip(joints, Self.joints(bands, closed: closed)) where inner[joint.1.start.vertex] == nil {
                let overlap = clipped(band.0, by: band.1)
                guard overlap.count > 2 else { continue }
                subtract(overlap, from: &polygons)
            }
            for (before, after) in joints {
                let corner = after.start
                join(at: corner.point, from: before.normal, to: after.normal, half: half, join: smooth.contains(corner.vertex) ? .round : pen.join, tolerance: tolerance, into: &polygons)
            }
            guard !closed, let first = sides.first, let last = sides.last else { return true }
            for (end, inward) in [(first.start.point, first.end.point), (last.end.point, last.start.point)] {
                switch pen.cap {
                case .butt:
                    break

                case .round:
                    let length = ((end.x - inward.x) * (end.x - inward.x) + (end.y - inward.y) * (end.y - inward.y)).squareRoot()
                    let out = ((end.x - inward.x) / length * half, (end.y - inward.y) / length * half)
                    let n = (-out.1, out.0)
                    add([end] + arc(around: end, from: n, through: out, to: (-n.0, -n.1), radius: half, tolerance: tolerance), to: &polygons)

                case .square:
                    let length = ((end.x - inward.x) * (end.x - inward.x) + (end.y - inward.y) * (end.y - inward.y)).squareRoot()
                    let out = ((end.x - inward.x) / length * half, (end.y - inward.y) / length * half)
                    let n = (-out.1, out.0)
                    add(
                        [
                            (end.x + n.0, end.y + n.1), (end.x + n.0 + out.0, end.y + n.1 + out.1),
                            (end.x - n.0 + out.0, end.y - n.1 + out.1), (end.x - n.0, end.y - n.1),
                        ],
                        to: &polygons
                    )
                }
            }
            return true
        }

        static func sides(of points: Polygon, closed: Bool, half: Double) -> [Side] {
            var sides: [Side] = []
            sides.reserveCapacity(points.count)
            for (vertex, (start, end)) in zip(points, points.dropFirst()).enumerated() {
                sides.append(Side(from: (vertex, start), to: (vertex &+ 1, end), half: half))
            }
            if closed, let last = points.last, let first = points.first {
                sides.append(Side(from: (points.count &- 1, last), to: (0, first), half: half))
            }
            return sides
        }

        static func joints<Part>(_ parts: [Part], closed: Bool) -> Zip2Sequence<ArraySlice<Part>, ArraySlice<Part>> {
            closed ? zip(parts.suffix(1) + parts.dropLast(), parts[...]) : zip(parts.dropLast(), parts.dropFirst())
        }

        static func join(
            at vertex: (x: Double, y: Double),
            from first: (x: Double, y: Double),
            to second: (x: Double, y: Double),
            half: Double,
            join: Picture.Plane.Path.Stroke.Join,
            tolerance: Double,
            into polygons: inout [Polygon]
        ) {
            let turn = first.x * second.y - first.y * second.x
            let side: Double = turn > 0 ? -1 : 1
            let outer1 = (vertex.x + side * first.x, vertex.y + side * first.y)
            let outer2 = (vertex.x + side * second.x, vertex.y + side * second.y)
            switch join {
            case .round:
                let a = (side * first.x, side * first.y)
                let b = (side * second.x, side * second.y)
                let middle = (a.0 + b.0, a.1 + b.1)
                let length = (middle.0 * middle.0 + middle.1 * middle.1).squareRoot()
                guard length > 0 else {
                    add(circle(at: vertex, radius: half, tolerance: tolerance), to: &polygons)
                    return
                }
                let through = (middle.0 / length * half, middle.1 / length * half)
                add([vertex] + arc(around: vertex, from: a, through: through, to: b, radius: half, tolerance: tolerance), to: &polygons)

            case .bevel:
                add([vertex, outer1, outer2], to: &polygons)

            case .miter(let limit):
                let cosine = (first.x * second.x + first.y * second.y) / (half * half)
                let ratio = 1 / ((1 + cosine) / 2).squareRoot()
                guard cosine > -1, ratio.isFinite, ratio <= limit.value else {
                    add([vertex, outer1, outer2], to: &polygons)
                    return
                }
                let middle = (side * (first.x + second.x), side * (first.y + second.y))
                let length = (middle.0 * middle.0 + middle.1 * middle.1).squareRoot()
                guard length > 0 else {
                    add([vertex, outer1, outer2], to: &polygons)
                    return
                }
                let reach = half * ratio
                let tip = (vertex.x + middle.0 / length * reach, vertex.y + middle.1 / length * reach)
                add([vertex, outer1, tip, outer2], to: &polygons)
            }
        }

        static func arc(
            around center: (x: Double, y: Double),
            from start: (Double, Double),
            through middle: (Double, Double),
            to end: (Double, Double),
            radius: Double,
            tolerance: Double
        ) -> Polygon {
            let step = tolerance < radius ? 2 * Double.math.acos(1 - tolerance / radius) : Double.pi / 4
            var points: Polygon = [(center.x + start.0, center.y + start.1)]
            let whole = (start.0 * middle.0 + start.1 * middle.1) / (radius * radius)
            if 2 * Double.math.acos(Swift.min(Swift.max(whole, -1), 1)) <= step {
                points.append((center.x + end.0, center.y + end.1))
                return points
            }
            for (from, to) in [(start, middle), (middle, end)] {
                let cosine = Swift.min(Swift.max((from.0 * to.0 + from.1 * to.1) / (radius * radius), -1), 1)
                let angle = Double.math.acos(cosine) * (from.0 * to.1 - from.1 * to.0 < 0 ? -1 : 1)
                let sides = Swift.min(Swift.max(Picture.Renderer.CPU.Box.pixels(angle.magnitude / step), 1), 512)
                for index in (1...sides) {
                    let turn = angle * Double(index) / Double(sides)
                    let c = Double.math.cos(turn)
                    let s = Double.math.sin(turn)
                    points.append((center.x + from.0 * c - from.1 * s, center.y + from.0 * s + from.1 * c))
                }
            }
            return points
        }

        static func circle(at center: (x: Double, y: Double), radius: Double, tolerance: Double) -> Polygon {
            let step = tolerance < radius ? 2 * Double.math.acos(1 - tolerance / radius) : Double.pi / 4
            let sides = Swift.min(Swift.max(Picture.Renderer.CPU.Box.pixels(2 * Double.pi / step), 8), 1024)
            return (0..<sides).map { index in
                let angle = 2 * Double.pi * Double(index) / Double(sides)
                return (center.x + radius * Double.math.cos(angle), center.y + radius * Double.math.sin(angle))
            }
        }

        static func clipped(_ subject: Polygon, by clip: Polygon) -> Polygon {
            let turning = area(clip) > 0 ? 1.0 : -1.0
            var output = subject
            around(clip) { a, b in
                func inside(_ p: (x: Double, y: Double)) -> Bool {
                    turning * ((b.x - a.x) * (p.y - a.y) - (b.y - a.y) * (p.x - a.x)) >= 0
                }
                func crossing(_ p: (x: Double, y: Double), _ q: (x: Double, y: Double)) -> (x: Double, y: Double) {
                    let dx = b.x - a.x
                    let dy = b.y - a.y
                    let side = dx * (p.y - a.y) - dy * (p.x - a.x)
                    let other = dx * (q.y - a.y) - dy * (q.x - a.x)
                    let t = side / (side - other)
                    return (p.x.interpolated(to: q.x, at: t), p.y.interpolated(to: q.y, at: t))
                }
                let input = output
                output = []
                output.reserveCapacity(input.count &+ 1)
                around(input) { p, q in
                    switch (inside(p), inside(q)) {
                    case (true, true): output.append(q)
                    case (true, false): output.append(crossing(p, q))

                    case (false, true):
                        output.append(crossing(p, q))
                        output.append(q)

                    case (false, false): break
                    }
                }
            }
            return output
        }

        private static func around(_ polygon: Polygon, _ side: ((x: Double, y: Double), (x: Double, y: Double)) -> Void) {
            guard let first = polygon.first else { return }
            var start = first
            for end in polygon.dropFirst() {
                side(start, end)
                start = end
            }
            side(start, first)
        }

        private static func double(_ polygon: Polygon) -> Double {
            guard let first = polygon.first else { return 0 }
            var total = 0.0
            var start = first
            for end in polygon.dropFirst() {
                total += start.x * end.y - end.x * start.y
                start = end
            }
            return total + (start.x * first.y - first.x * start.y)
        }

        static func area(_ polygon: Polygon) -> Double { double(polygon) / 2 }

        static func subtract(_ polygon: Polygon, from polygons: inout [Polygon]) {
            let total = area(polygon)
            guard total != 0, total.isFinite else { return }
            polygons.append(total < 0 ? polygon : polygon.reversed())
        }

        static func add(_ polygon: Polygon, to polygons: inout [Polygon]) {
            let area = double(polygon)
            guard area != 0, area.isFinite else { return }
            polygons.append(area > 0 ? polygon : polygon.reversed())
        }
    }
#endif
