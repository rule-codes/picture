import Testing

extension `Picture CPU Tests` {
    @Suite
    struct `The edges a graphics card fills cover what the renderer in pure Swift draws` {}
}

#if CPU
    import Numeric
    import Picture

    @testable import Picture_CPU

    extension `Picture CPU Tests`.`The edges a graphics card fills cover what the renderer in pure Swift draws` {
        typealias Tests = `Picture CPU Tests`
        typealias Edges = Picture.Renderer.Edges
        typealias Path = Picture.Plane.Path

        static let area = Picture.Renderer.CPU.Box(left: 0, top: 0, right: 40, bottom: 40)

        static func open(_ points: [Picture.Plane.Point<2>]) -> Path {
            let sides = zip(points, points.dropFirst()).map { start, end in Path.Segment.line(.init(start: start, end: end)) }
            return Path(subpaths: [.init(start: points[0], segments: sides, isClosed: false)])
        }

        static func ring(_ points: [Picture.Plane.Point<2>]) -> Path {
            var path = open(points + points.prefix(1))
            path.subpaths = path.subpaths.map { .init(start: $0.start, segments: $0.segments, isClosed: true) }
            return path
        }

        static let paths: [(name: String, path: Path)] = [
            ("line", open([Tests.at(8, 10), Tests.at(31, 24)])),
            ("corner", open([Tests.at(8, 30), Tests.at(20, 9), Tests.at(32, 30)])),
            ("corner the other way", open([Tests.at(8, 9), Tests.at(20, 30), Tests.at(32, 9)])),
            ("sharp turn, then a short side", open([Tests.at(8, 30), Tests.at(20, 10), Tests.at(22, 14), Tests.at(34, 14)])),
            ("short side, then a sharp turn", open([Tests.at(34, 14), Tests.at(22, 14), Tests.at(20, 10), Tests.at(8, 30)])),
            ("short turns", open([Tests.at(8, 20), Tests.at(18, 20), Tests.at(19, 22), Tests.at(20, 20), Tests.at(32, 20)])),
            ("ring", Path.circle(center: Tests.at(20, 20), radius: 11)),
            ("square", Tests.rectangle(10, 10, 20, 20)),
        ]

        static func winding(_ edges: Edges, _ x: Float, _ y: Float) -> Int {
            edges.ends.reduce(0) { total, end in
                guard (end.y <= y) != (end.w <= y) else { return total }
                let across = end.x + (y - end.y) / (end.w - end.y) * (end.z - end.x)
                return across > x ? total + (end.w > end.y ? 1 : -1) : total
            }
        }

        static func agree(_ edges: Edges, _ drawn: Tests.Canvas, _ name: String) {
            var apart = 0
            for (x, y) in Tests.positions(40, 40) {
                let alpha = Tests.at(drawn, x, y).alpha
                guard alpha < 0.01 || alpha > 0.99 else { continue }
                let turns = winding(edges, Float(x) + 0.5, Float(y) + 0.5)
                if (edges.evenOdd ? !turns.isMultiple(of: 2) : turns != 0) != (alpha > 0.5) { apart += 1 }
            }
            #expect(apart == 0, "\(name): \(apart) pixels on the other side")
        }

        @Test
        func `The edges of a filled path hold the pixels the path fills, under either rule and under a transform`() throws {
            let turned = Picture.Transform(rows: [[0.9, 0.3, -4], [-0.2, 0.8, 6]])
            let ring = Path(subpaths: Path.circle(center: Tests.at(20, 20), radius: 14).subpaths + Path.circle(center: Tests.at(20, 20), radius: 7).subpaths)
            for (evenOdd, rule): (Bool, Direction::Direction.Winding.Rule) in [(false, .nonzero), (true, .evenodd)] {
                for transform in [Picture.Transform?.none, turned] {
                    let edges = Edges(try Edges.filling(ring), under: transform, evenOdd: evenOdd, in: Self.area)
                    let shape: Picture = [Tests.fill(ring, .white, rule: rule)]
                    let drawn = try Tests.drawn([.group(.init(shape, transform: transform ?? .identity))], on: Tests.canvas(40, 40))
                    Self.agree(edges, drawn, "\(rule), \(transform == nil ? "plain" : "turned")")
                }
            }
        }

        @Test
        func `The edges of a stroke hold the pixels the stroke covers, with every join and cap`() throws {
            for (name, path) in Self.paths {
                for join: Path.Stroke.Join in [.miter(limit: 4), .miter(limit: 1), .round, .bevel] {
                    for cap in Path.Stroke.Cap.allCases {
                        let pen = Path.Stroke(width: 5, join: join, cap: cap)
                        let rings = try #require(try Edges.stroking(path, with: pen, tolerance: Picture.Renderer.CPU.tolerance), "\(name)")
                        let edges = Edges(rings, evenOdd: false, in: Self.area)
                        let drawn = try Tests.drawn([.shape(.init(path, stroke: .init(.solid(.white), pen: pen)))], on: Tests.canvas(40, 40))
                        Self.agree(edges, drawn, "\(name), \(join), \(cap)")
                    }
                }
            }
        }

        @Test
        func `A point is a dot under a round cap and nothing under a butt one, and what needs the whole outline is left`() throws {
            let point = Self.open([Tests.at(20, 20), Tests.at(20, 20)])
            let back = Self.open([Tests.at(8, 20), Tests.at(30, 20), Tests.at(12, 20)])
            func rings(_ path: Path, _ width: Double, _ cap: Path.Stroke.Cap) throws -> Edges.Rings? {
                try Edges.stroking(path, with: .init(width: .quantized(width), join: .round, cap: cap), tolerance: 0.05)
            }
            let dot = try #require(try rings(point, 6, .round))
            #expect(dot.count == 1)
            #expect(abs(abs(Edges.area(dot[0])) - 9 * Double.pi) < 0.6)
            #expect(try rings(point, 6, .butt)?.isEmpty == true)
            #expect(try rings(point, 6, .square) == nil)
            #expect(try rings(back, 4, .butt) == nil)
            #expect(try rings(back, 0, .butt) == nil)
        }

        @Test
        func `A side too short for the turn at its end keeps its whole band, and what two bands share is taken out once`() throws {
            func rings(_ side: Double) throws -> [Double] {
                let path = Self.open([Tests.at(0, 0), Tests.at(side, 0), Tests.at(side, 10)])
                return try #require(try Edges.stroking(path, with: .init(width: 2, join: .bevel, cap: .butt), tolerance: 0.05)).map(Edges.area)
            }
            #expect(try rings(1.5).allSatisfy { $0 > 0 } && rings(1.5).count == 3)
            #expect(try rings(0.5) == [1, 20, -0.5, 0.5])
            #expect(try rings(1).count == 3)
        }

        @Test
        func `A corner that reaches just as far as its limit is pointed, and one a step further is cut off`() throws {
            let path = Self.open([Tests.at(0, 0), Tests.at(10, 0), Tests.at(10, 10)])
            let reach = 1 / 0.5.squareRoot()
            for (limit, corners) in [(reach, 4), (reach.nextDown, 3)] {
                let rings = try Edges.stroking(path, with: .init(width: 2, join: .miter(limit: .init(limit)), cap: .butt), tolerance: 0.05)
                #expect(rings?.last?.count == corners)
            }
        }

        @Test
        func `A turn to within a millionth of straight back is left, and one a little wider is drawn`() throws {
            func rings(_ rise: Double) throws -> Int? {
                let path = Self.open([Tests.at(0, 0), Tests.at(1, 0), Tests.at(0, rise)])
                return try Edges.stroking(path, with: .init(width: 2, join: .bevel, cap: .butt), tolerance: 0.05)?.count
            }
            #expect(try rings(0x1.4p-20) != nil)
            #expect(try rings(0x1.8p-21) == nil)
            #expect(try rings(.nan) == nil)
        }

        @Test
        func `A line that starts away from where the last one ended is joined to it`() throws {
            let path = Path(subpaths: [.init(start: Tests.at(0, 0), segments: [.line(.init(start: Tests.at(0, 10), end: Tests.at(20, 10)))], isClosed: false)])
            #expect(try Edges.stroking(path, with: .init(width: 2, join: .bevel, cap: .butt), tolerance: 0.05)?.count == 3)
        }

        @Test
        func `A ring of no side has no edges, whatever its point`() {
            #expect(Edges([[], [(3, .nan)]], evenOdd: false, in: Self.area).ends.isEmpty)
        }

        @Test
        func `A curve under a tolerance of nothing is refused, and a line under any is not`() throws {
            func rings(_ path: Path) throws -> Edges.Rings? { try Edges.stroking(path, with: .init(width: 2, join: .bevel, cap: .butt), tolerance: 0) }
            #expect(throws: Picture.Renderer.Error.path(.tolerance)) { try rings(Path.circle(center: Tests.at(20, 20), radius: 11)) }
            #expect(try rings(Self.paths[0].path)?.count == 1)
        }

        @Test
        func `A pen no wider than its tolerance has round ends of quarter turns, halved`() throws {
            let line = try #require(try Edges.stroking(Self.paths[0].path, with: .init(width: 2, join: .round, cap: .round), tolerance: 1))
            #expect(line.map(\.count) == [6, 6, 6])
        }

        @Test
        func `A shape clipped by another is what both hold, whichever way the other turns`() {
            let subject: Edges.Polygon = [(0, 0), (4, 0), (4, 4), (0, 4)]
            let clip: Edges.Polygon = [(2, 1), (6, 1), (6, 3), (2, 3)]
            for clip in [clip, clip.reversed()] {
                let both = Edges.clipped(subject, by: clip)
                #expect(Edges.area(both) == 4)
                #expect(both.allSatisfy { (2...4).contains($0.x) && (1...3).contains($0.y) })
            }
            #expect(Edges.clipped(subject, by: [(6, 4), (5, 0), (6, 0)]).isEmpty)
        }

        @Test
        func `A shape is added turning one way and taken out turning the other, and one without area is neither`() {
            let square: Edges.Polygon = [(0, 0), (2, 0), (2, 2), (0, 2)]
            var polygons: [Edges.Polygon] = []
            for polygon: Edges.Polygon in [square, square.reversed(), [], [(0, 0), (1, 1), (3, 3)]] {
                Edges.add(polygon, to: &polygons)
                Edges.subtract(polygon, from: &polygons)
            }
            #expect(polygons.map(Edges.area) == [4, -4, 4, -4])
            #expect(Edges.area([]) == 0)
        }

        @Test
        func `Edges are listed in each row they cross, and in no other`() throws {
            let edges = Edges(try Edges.filling(Path.circle(center: Tests.at(20, 14), radius: 17)), evenOdd: false, in: Self.area)
            let binned = try edges.binned(rows: 24)
            #expect(binned.ends == edges.ends)
            #expect(binned.offsets.count == 25)
            for row in 0..<24 {
                let listed = Set(binned.indices[Int(binned.offsets[row])..<Int(binned.offsets[row + 1])].map { Int($0) })
                let crossing = edges.ends.indices.filter { index in
                    let end = edges.ends[index]
                    return min(end.y, end.w) < Float(row + 1) && max(end.y, end.w) > Float(row)
                }
                #expect(listed == Set(crossing), "row \(row)")
            }
            #expect(try edges.binned(rows: 0).indices.isEmpty)
        }

        @Test
        func `Edges that cross more rows together than a list can count are unsupported`() throws {
            let side: SIMD4<Float> = SIMD4(0, 0, 0, 0x1p30)
            #expect(throws: Picture.Renderer.Error.unsupported) { try Edges(ends: [side, side, side], evenOdd: false).binned(rows: 1 << 30) }
            for rows in [Int(Int32.max), .max] {
                #expect(throws: Picture.Renderer.Error.unsupported) { try Edges(ends: [], evenOdd: false).binned(rows: rows) }
            }
        }

        @Test
        func `Edges beyond the first and the last row are listed in the rows there are, and a level edge in none`() throws {
            let edges = Edges(ends: [SIMD4(0, -0x1p40, 0, 0x1p40), SIMD4(0, 1.5, 9, 1.5), SIMD4(0, 3, 0, 1), SIMD4(0, 5, 0, 9), SIMD4(0, .nan, 0, 2)], evenOdd: false)
            let binned = try edges.binned(rows: 4)
            #expect(binned.offsets == [0, 1, 3, 5, 6])
            #expect(binned.indices == [0, 0, 2, 0, 2, 0])
            #expect(try edges.binned(rows: -1).offsets == [0])
        }

        @Test
        func `A round pen too wide for its tolerance is drawn with the most sides a circle and an arc have`() throws {
            let point = Self.open([Tests.at(20, 20), Tests.at(20, 20)])
            let pen = Path.Stroke(width: 0x1p80, join: .round, cap: .round)
            let dot = try #require(try Edges.stroking(point, with: pen, tolerance: 0.05))
            #expect(dot.map(\.count) == [1024])
            let line = try #require(try Edges.stroking(Self.paths[0].path, with: pen, tolerance: 0.05))
            #expect(line.map(\.count) == [6, 1026, 1026])
            #expect(Edges.circle(at: (0, 0), radius: 1, tolerance: 1).count == 8)
        }

        @Test
        func `A closed outline has a corner more than the open one through the same points`() throws {
            let points = [Tests.at(10, 10), Tests.at(30, 10), Tests.at(20, 28)]
            func rings(_ path: Path) throws -> Edges.Rings {
                try #require(try Edges.stroking(path, with: .init(width: 2, join: .miter(limit: 10), cap: .butt), tolerance: 0.05))
            }
            let closed = try rings(Self.ring(points))
            #expect(closed.count == 6)
            #expect(try rings(Self.open(points + points.prefix(1))).count == 5)
            let covered: Double = closed.reduce(0.0) { $0 + Edges.area($1) }
            let around: Double = 20 + 2 * (424.0 as Double).squareRoot()
            #expect(abs(covered - 2 * around) < 1e-9)
        }

        @Test
        func `The tolerance under a transform is never coarser than the renderer's, and steps with the stretch`() {
            func tolerance(_ scale: Double) -> Double { Edges.tolerance(Picture.Transform(rows: [[scale, 0, 0], [0, scale, 0]])) }
            for scale in [0.01, 0.5, 1, 1.1, 3, 40, 0x1p50] {
                #expect(tolerance(scale) * max(scale, 1e-9) <= Picture.Renderer.CPU.tolerance * 1.000_001, "\(scale)")
            }
            #expect(tolerance(3) == tolerance(3.1))
            #expect(Edges.tolerance(Picture.Transform(rows: [[0x1p-40, 0, 0], [0, 0, 0]])) == Picture.Renderer.CPU.tolerance)
            #expect(tolerance(3) > tolerance(6))
        }
    }
#endif
