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
        package func binned(rows: Int) -> Self {
            var binned = self
            let rows = Swift.max(rows, 0)
            var spans: [(first: Int, last: Int)] = []
            spans.reserveCapacity(ends.count)
            var counts = [Int32](repeating: 0, count: rows + 1)
            for end in ends {
                let low = Double(Swift.min(end.y, end.w))
                let high = Double(Swift.max(end.y, end.w))
                guard high > low, rows > 0 else {
                    spans.append((0, -1))
                    continue
                }
                let first = Int(Swift.min(Swift.max(low.rounded(.down), 0), Double(rows)))
                let last = Int(Swift.min(Swift.max(high.rounded(.up) - 1, -1), Double(rows - 1)))
                spans.append((first, last))
                if first <= last {
                    for row in (first...last) { counts[row] += 1 }
                }
            }
            var offsets = [Int32](repeating: 0, count: rows + 1)
            var total: Int32 = 0
            for row in (0..<rows) {
                offsets[row] = total
                total += counts[row]
            }
            offsets[rows] = total
            var next = offsets
            var indices = [Int32](repeating: 0, count: Int(total))
            for (index, span) in spans.enumerated() where span.first <= span.last {
                for row in (span.first...span.last) {
                    indices[Int(next[row])] = Int32(index)
                    next[row] += 1
                }
            }
            binned.offsets = offsets
            binned.indices = indices
            return binned
        }
    }

    extension Picture.Renderer.Edges {
        package typealias Rings = [[(x: Double, y: Double)]]

        typealias Polygon = [(x: Double, y: Double)]

        package init(_ rings: Rings, under transform: Picture.Transform? = nil, evenOdd: Bool, in area: Picture.Renderer.CPU.Box) {
            var ends: [SIMD4<Float>] = []
            ends.reserveCapacity(rings.reduce(0) { $0 + $1.count })
            let map = transform.map { t in (t[0, 0], t[0, 1], t[0, 2], t[1, 0], t[1, 1], t[1, 2]) }
            for ring in rings {
                guard ring.count > 1 else { continue }
                func point(_ index: Int) -> (x: Double, y: Double) {
                    let p = ring[index]
                    guard let t = map else { return p }
                    return (x: t.0 * p.x + t.1 * p.y + t.2, y: t.3 * p.x + t.4 * p.y + t.5)
                }
                let first = point(0)
                var start = first
                for index in 1..<ring.count {
                    let end = point(index)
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
                if subpath.isClosed, points.count > 1, let last = points.last, Self.same(points[0], last) { points.removeLast() }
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
            let scale = Swift.max(1, abs(a.x), abs(a.y), abs(b.x), abs(b.y))
            return abs(a.x - b.x) <= 1e-9 * scale && abs(a.y - b.y) <= 1e-9 * scale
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
            let count = points.count
            let pieces = closed ? count : count - 1
            func normal(_ piece: Int) -> (x: Double, y: Double) {
                let a = points[piece]
                let b = points[(piece + 1) % count]
                let length = ((b.x - a.x) * (b.x - a.x) + (b.y - a.y) * (b.y - a.y)).squareRoot()
                return (-(b.y - a.y) / length * half, (b.x - a.x) / length * half)
            }
            let joined = closed ? Array(0..<count) : Array(1..<Swift.max(count - 1, 1))
            var inner: [Int: (x: Double, y: Double)] = [:]
            for vertex in joined {
                let first = normal((vertex - 1 + pieces) % pieces)
                let second = normal(vertex % pieces)
                let sum = (first.x + second.x, first.y + second.y)
                let square = sum.0 * sum.0 + sum.1 * sum.1
                guard square > 1e-12 * half * half else { return false }
                let side: Double = first.x * second.y - first.y * second.x > 0 ? -1 : 1
                let reach = 2 * half * half / square
                inner[vertex] = (points[vertex].x - side * sum.0 * reach, points[vertex].y - side * sum.1 * reach)
            }
            func into(_ vertex: Int, along piece: Int) -> Double {
                guard let crossing = inner[vertex] else { return 0 }
                let a = points[piece]
                let b = points[(piece + 1) % count]
                let length = ((b.x - a.x) * (b.x - a.x) + (b.y - a.y) * (b.y - a.y)).squareRoot()
                return abs((crossing.x - points[vertex].x) * (b.x - a.x) / length + (crossing.y - points[vertex].y) * (b.y - a.y) / length)
            }
            for piece in (0..<pieces) {
                let start = piece
                let end = (piece + 1) % count
                let a = points[start]
                let b = points[end]
                let length = ((b.x - a.x) * (b.x - a.x) + (b.y - a.y) * (b.y - a.y)).squareRoot()
                while into(start, along: piece) + into(end, along: piece) > length {
                    if into(start, along: piece) >= into(end, along: piece) { inner[start] = nil } else { inner[end] = nil }
                }
            }
            var bands: [Polygon] = []
            for piece in (0..<pieces) {
                let start = piece
                let end = (piece + 1) % count
                let a = points[start]
                let b = points[end]
                let n = normal(piece)
                let length = ((b.x - a.x) * (b.x - a.x) + (b.y - a.y) * (b.y - a.y)).squareRoot()
                let along: (Double, Double) = ((b.x - a.x) / length, (b.y - a.y) / length)
                func corners(at vertex: Int, _ point: (x: Double, y: Double)) -> (left: (x: Double, y: Double), right: (x: Double, y: Double), into: Double) {
                    guard let crossing = inner[vertex] else {
                        return ((point.x + n.x, point.y + n.y), (point.x - n.x, point.y - n.y), 0)
                    }
                    let dx: Double = crossing.x - point.x
                    let dy: Double = crossing.y - point.y
                    let into: Double = abs(dx * along.0 + dy * along.1)
                    let left: (x: Double, y: Double) = (point.x + n.x, point.y + n.y)
                    let right: (x: Double, y: Double) = (point.x - n.x, point.y - n.y)
                    if dx * n.x + dy * n.y > 0 { return (crossing, right, into) }
                    return (left, crossing, into)
                }
                let head = corners(at: start, a)
                let tail = corners(at: end, b)
                let band: Polygon = [head.left, tail.left, b, tail.right, head.right, a]
                bands.append(band)
                add(band, to: &polygons)
            }
            for vertex in joined where inner[vertex] == nil {
                let before = bands[(vertex - 1 + pieces) % pieces]
                let after = bands[vertex % pieces]
                let overlap = clipped(before, by: after)
                guard overlap.count > 2 else { continue }
                subtract(overlap, from: &polygons)
            }
            for vertex in joined {
                let before = (vertex - 1 + pieces) % pieces
                let after = vertex % pieces
                join(at: points[vertex], from: normal(before), to: normal(after), half: half, join: smooth.contains(vertex) ? .round : pen.join, tolerance: tolerance, into: &polygons)
            }
            guard !closed else { return true }
            for (end, inward) in [(points[0], points[1]), (points[count - 1], points[count - 2])] {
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
                let sides = Swift.min(Swift.max(Int((abs(angle) / step).rounded(.up)), 1), 512)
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
            let sides = Swift.min(Swift.max(Int((2 * Double.pi / step).rounded(.up)), 8), 1024)
            return (0..<sides).map { index in
                let angle = 2 * Double.pi * Double(index) / Double(sides)
                return (center.x + radius * Double.math.cos(angle), center.y + radius * Double.math.sin(angle))
            }
        }

        static func clipped(_ subject: Polygon, by clip: Polygon) -> Polygon {
            let turning = area(clip) > 0 ? 1.0 : -1.0
            var output = subject
            for index in clip.indices {
                let a = clip[index]
                let b = clip[(index + 1) % clip.count]
                guard !output.isEmpty else { return [] }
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
                output.reserveCapacity(input.count + 1)
                for index in input.indices {
                    let p = input[index]
                    let q = input[(index + 1) % input.count]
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

        static func area(_ polygon: Polygon) -> Double {
            var total = 0.0
            for index in polygon.indices {
                let a = polygon[index]
                let b = polygon[(index + 1) % polygon.count]
                total += a.x * b.y - b.x * a.y
            }
            return total / 2
        }

        static func subtract(_ polygon: Polygon, from polygons: inout [Polygon]) {
            let total = area(polygon)
            guard total != 0, total.isFinite else { return }
            polygons.append(total < 0 ? polygon : polygon.reversed())
        }

        static func add(_ polygon: Polygon, to polygons: inout [Polygon]) {
            var area = 0.0
            for index in polygon.indices {
                let a = polygon[index]
                let b = polygon[(index + 1) % polygon.count]
                area += a.x * b.y - b.x * a.y
            }
            guard area != 0, area.isFinite else { return }
            polygons.append(area > 0 ? polygon : polygon.reversed())
        }
    }
#endif
