import Shader
import Testing

@testable import Picture_Shader

extension `Shader Tests` {
    @Suite
    struct `A pass over a render target gives what the kernel of the same step gives` {
        typealias Cases = `Metal Tests`.Cases
        typealias Case = `Metal Tests`.Case

        static let columns = 60
        static let rows = 40

        static func page(_ bytes: [UInt8], columns: Int, rows: Int) -> Buffers.Page {
            let halves = bytes.withUnsafeBytes { unsafe [SIMD4<Float16>]($0.bindMemory(to: SIMD4<Float16>.self)) }
            return .init(pixels: halves.map { SIMD4<Float>($0) }, columns: columns, rows: rows)
        }

        static func halves(_ bytes: [UInt8]) -> [SIMD4<Float>] { page(bytes, columns: 0, rows: 0).pixels }

        static func farthest(_ drawn: [SIMD4<Float>], _ wanted: [SIMD4<Float>]) -> Float {
            guard drawn.count == wanted.count, !drawn.isEmpty else { return .infinity }
            return zip(drawn, wanted).reduce(0) { farthest, pair in
                let away = pair.0 - pair.1
                return Swift.max(farthest, Swift.max(away.max(), -away.min()))
            }
        }

        static func over(_ source: [SIMD4<Float>], _ backdrop: [SIMD4<Float>]) -> [SIMD4<Float>] {
            zip(source, backdrop).map { $0 + $1 * SIMD4(repeating: 1 - $0.w) }
        }
    }
}

extension `Shader Tests`.`A pass over a render target gives what the kernel of the same step gives` {
    @Test
    func `A sheet is shown and encoded in the same bytes on each way to the screen`() {
        let test = Cases.named("encode", columns: Self.columns, rows: Self.rows)
        let sheet = Self.page(test.arguments[0]!, columns: Self.columns, rows: Self.rows)
        let bytes = test.swift()[0]
        let wanted = stride(from: 0, to: bytes.count, by: 4).map { place in
            SIMD4<Float>(Float(bytes[place + 2]), Float(bytes[place + 1]), Float(bytes[place]), Float(bytes[place + 3]))
        }
        let size = SIMD2<Int32>(Int32(Self.columns), Int32(Self.rows))

        var present = `Shader Tests`.Buffers(test, [0, 2, 9, 9])
        present.bytes[2] = `Shader Tests`.Buffers([size]).bytes[0]
        present.bytes[3] = [UInt8](repeating: 0, count: wanted.count * 16)
        present.run { Painter.Present($0).run(over: .init(columns: UInt32(Self.columns) + 1, rows: UInt32(Self.rows) + 1)) }
        #expect((present.values(3) as [SIMD4<Float>]).map { ($0 * 255).rounded(.toNearestOrEven) } == wanted)

        var presented = `Shader Tests`.Buffers(test, [2])
        presented.textures = [sheet]
        let drawn = presented.drawn(Painter.Presented.self, columns: Self.columns, rows: Self.rows)
        #expect(drawn.map { ($0 * 255).rounded(.toNearestOrEven) } == wanted)

        var encoding = `Shader Tests`.Buffers(test, [1, 2, 9])
        encoding.bytes[2] = `Shader Tests`.Buffers([size]).bytes[0]
        encoding.textures = [sheet]
        encoding.run { Painter.Encoding($0).run(at: .init(column: UInt32(Self.columns), row: 0)) }
        #expect(encoding.bytes[0] == test.arguments[1])
        encoding.run { Painter.Encoding($0).run(over: .init(columns: UInt32(Self.columns) + 1, rows: UInt32(Self.rows) + 1)) }
        #expect(encoding.bytes[0] == bytes)
    }

    @Test(arguments: ["chain across", "chain down"])
    func `A spread of taps gives what the chain gives`(name: String) {
        let test = Cases.named(name, columns: Self.columns, rows: Self.rows)
        var spread = `Shader Tests`.Buffers(test, [5, 6, 2, 3, 4])
        spread.textures = [Self.page(test.arguments[0]!, columns: Self.columns - 9, rows: Self.rows - 7)]
        let drawn = spread.drawn(Painter.Spread.self, columns: Self.columns, rows: Self.rows)
        #expect(Self.farthest(drawn, Self.halves(test.swift()[0])) < 2e-3)
    }

    @Test
    func `A drift read by a second pass moves a sheet as the displacement does`() {
        let test = Cases.named("displacement", columns: Self.columns, rows: Self.rows)
        var drift = `Shader Tests`.Buffers(test, [3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13])
        let moved = drift.drawn(Painter.Drift.self, columns: Self.columns, rows: Self.rows)
        #expect(Set(moved).count > 1)
        var shifted = `Shader Tests`.Buffers(test, [3, 1])
        shifted.textures = [
            Self.page(test.arguments[0]!, columns: Self.columns - 9, rows: Self.rows - 7), .init(pixels: moved, columns: Self.columns, rows: Self.rows),
        ]
        let drawn = shifted.drawn(Painter.Shifted.self, columns: Self.columns, rows: Self.rows)
        #expect(Self.farthest(drawn, Self.halves(test.swift()[0])) < 2e-3)
    }

    @Test(arguments: [Int32(0), 1, 2, 3, 4])
    func `Grain read by a second pass changes a sheet as the grain kernel does`(count: Int32) {
        var test = Cases.named("grain", columns: Self.columns, rows: Self.rows)
        test.bind(4, (0..<4).map { SIMD4<Float>(0.7 + Float($0) * 1.3, 0.04 + Float($0) * 0.05, 0, 0) })
        test.bind(6, count)
        var grit = `Shader Tests`.Buffers(test, [1, 2, 3, 4, 5, 6])
        let changes = grit.drawn(Painter.Grit.self, columns: Self.columns, rows: Self.rows)
        #expect(Set(changes).count > (count > 0 ? 1 : 0))
        for change in changes { for which in Int(count)..<4 { #expect(change[which] == 0) } }
        for which in 0..<Int(count) { #expect(changes.contains { $0[which] != 0 }) }
        var grained = `Shader Tests`.Buffers(test, [1, 1, 6])
        grained.textures = [
            Self.page(test.arguments[0]!, columns: Self.columns, rows: Self.rows), .init(pixels: changes, columns: Self.columns, rows: Self.rows),
        ]
        let drawn = grained.drawn(Painter.Grained.self, columns: Self.columns, rows: Self.rows)
        #expect(Self.farthest(drawn, Self.halves(test.swift()[0])) < 4e-3)
    }

    @Test(arguments: ["paint solid", "paint linear", "paint radial", "pictured"], [false, true])
    func `A paint under a page of windings gives what it gives under its coverage`(name: String, clipped: Bool) {
        var test = Cases.named(name, columns: Self.columns, rows: Self.rows)
        if !clipped {
            let modes: [Int32] = `Shader Tests`.Buffers(test, [6]).values(0)
            test.bind(6, name == "pictured" ? [0] : [modes[0], 0, modes[2], modes[3]])
        }
        let wanted = Self.halves(test.swift()[0])
        let shares: [Float] = `Shader Tests`.Buffers(test, [3]).values(0)
        let page = `Shader Tests`.Buffers.Page(pixels: shares.map { SIMD4($0 * 0.75, $0 * 0.25, 0, 0) }, columns: Self.columns, rows: Self.rows)
        let pictured = name == "pictured"
        var buffers = `Shader Tests`.Buffers(test, [Int](0...(pictured ? 10 : 11)))
        buffers.bytes += `Shader Tests`.Buffers([SIMD4<Int32>.zero], [SIMD4<Float>.zero]).bytes
        buffers.textures = [page]
        if pictured { buffers.textures.append(Self.page(test.arguments[7]!, columns: Self.columns - 9, rows: Self.rows - 7)) }
        let drawn =
            pictured
            ? buffers.drawn(Painter.Print.self, columns: Self.columns, rows: Self.rows)
            : buffers.drawn(Painter.Brush.self, columns: Self.columns, rows: Self.rows)
        #expect(Self.farthest(Self.over(drawn, Self.halves(test.arguments[0]!)), wanted) < 2e-3)
        let grid = Shader.Grid(columns: UInt32(Self.columns) + 1, rows: UInt32(Self.rows) + 1)
        buffers.run { arguments in
            if pictured { Painter.Imaged(arguments).run(over: grid) } else { Painter.Brushed(arguments).run(over: grid) }
        }
        #expect(Self.farthest(Self.halves(buffers.bytes[0]), wanted) < 2e-3)
    }

    @Test(arguments: [false, true])
    func `Edges swept pixel by pixel wind as the covering kernel winds, under either rule`(odd: Bool) {
        let points: [SIMD2<Float>] = [
            SIMD2(-4, 2.25), SIMD2(25.5, 1), SIMD2(9.25, 14.5), SIMD2(9.25, 3), SIMD2(2.75, 11), SIMD2(40, 7.5), SIMD2(-3, 15), SIMD2(-3, 9),
        ]
        let edges = points.indices.map { SIMD4(points[$0].x, points[$0].y, points[($0 + 1) % points.count].x, points[($0 + 1) % points.count].y) }
        let (columns, rows) = (24, 16)
        var cover = `Shader Tests`.Buffers(
            edges,
            [SIMD4<Int32>(Int32(columns), Int32(rows), 0, odd ? 1 : 0)],
            [Float](repeating: 9, count: (columns + 2) * rows),
            [Float](repeating: 9, count: columns * rows),
            (0...rows).map { Int32($0 * edges.count) },
            (0..<(rows * edges.count)).map { Int32($0 % edges.count) }
        )
        cover.run { Painter.Cover($0).run(over: .init(columns: 2, rows: UInt32(rows) + 1)) }
        let covered: [Float] = cover.values(3)
        var page = [SIMD4<Float>](repeating: .zero, count: columns * rows)
        for edge in edges {
            var none = `Shader Tests`.Buffers([Int32(0)])
            let swept = none.drawn(Painter.Swept.self, columns: columns, rows: rows, .init(first: edge))
            for place in page.indices { page[place] += swept[place] }
        }
        for place in page.indices {
            let winding = Painter.Winding.share(page[place], odd: odd)
            #expect((winding - covered[place]).magnitude < 1e-4, "\(place % columns) \(place / columns): \(winding), \(covered[place])")
        }
        #expect(covered.contains { $0 == 0 } && covered.contains { $0 > 0.999 } && covered.contains { $0 > 0.1 && $0 < 0.9 })
    }

    @Test
    func `An edge winds one way going down and the other going up`() {
        for (edge, sign) in [(SIMD4<Float>(0.5, 0, 0.5, 2), Float(1)), (SIMD4<Float>(0.5, 2, 0.5, 0), -1)] {
            #expect(Painter.Swept.share(edge, 0, 1) == 0.5 * sign)
            var cover = `Shader Tests`.Buffers([edge], [SIMD4<Int32>(2, 1, 0, 0)], [Float](repeating: 0, count: 4), [Float(0), 0], [Int32(0), 1], [Int32(0)])
            cover.run { Painter.Cover($0).run(at: .init(column: 0, row: 0)) }
            #expect(cover.values(2) == [0.5 * sign, 0.5 * sign, 0, 0])
        }
        for (odd, wanted) in [(Int32(0), Float(1)), (1, 0)] {
            var page = `Shader Tests`.Buffers([Int32(0)])
            page.textures = [.init(pixels: [.zero, SIMD4(1.5, 0.5, 0, 0)], columns: 2, rows: 1)]
            #expect(page.run { Painter.Winding($0.texture(0), SIMD4(1, 0, odd, 0), .zero).share(at: .init(column: 0, row: 0)) } == wanted)
        }
    }

    @Test
    func `A square covers each pixel by the part it holds`() {
        let corners: [SIMD2<Float>] = [SIMD2(1.25, 0.5), SIMD2(1.25, 2), SIMD2(3.5, 2), SIMD2(3.5, 0.5)]
        let edges = corners.indices.map { SIMD4(corners[$0].x, corners[$0].y, corners[($0 + 1) % 4].x, corners[($0 + 1) % 4].y) }
        var cover = `Shader Tests`.Buffers(
            edges,
            [SIMD4<Int32>(5, 2, 0, 0)],
            [Float](repeating: 0, count: 14),
            [Float](repeating: 0, count: 10),
            [Int32(0), 4, 8],
            [Int32(0), 1, 2, 3, 0, 1, 2, 3]
        )
        cover.run { Painter.Cover($0).run(over: .init(columns: 1, rows: 2)) }
        #expect(cover.values(3) == [Float(0), 0.375, 0.5, 0.25, 0, 0, 0.75, 1, 0.5, 0])

        var page = `Shader Tests`.Buffers([SIMD4<Int32>.zero])
        page.textures = [.init(pixels: [.zero], columns: 1, rows: 1)]
        let shares = page.run { arguments in
            let winding = Painter.Winding(arguments.texture(0), SIMD4(0, 0, 0, 1), SIMD4(1.25, 0.5, 3.5, 2))
            return (0..<10).map { winding.share(at: .init(column: UInt32($0 % 5), row: UInt32($0 / 5))) }
        }
        #expect(shares == [0, 0.375, 0.5, 0.25, 0, 0, 0.75, 1, 0.5, 0])
    }

    @Test(arguments: [Int32(0), 1, 2])
    func `A layer is drawn, or leaves what it covers or what it does not`(kind: Int32) {
        let box = SIMD4<Int32>(10, 20, 13, 21)
        var layered = `Shader Tests`.Buffers(
            [SIMD4<Float16>](repeating: .zero, count: 3),
            [box],
            [Int32(0)],
            [Int32(0)],
            [SIMD4<Int32>(11, 20, 13, 21)],
            [Float(1), 1, 0.5],
            [box],
            [SIMD4<Int32>(kind, 0, 1, 0)],
            [Float(0.5)]
        )
        layered.textures = [.init(pixels: [SIMD4(1, 0.5, 0, 1), SIMD4(0, 0.5, 0.25, 0.5)], columns: 2, rows: 1)]
        let wanted: [SIMD4<Float>] =
            switch kind {
            case 0: [.zero, SIMD4(0.5, 0.25, 0, 0.5), SIMD4(0, 0.125, 0.0625, 0.125)]
            case 1: [SIMD4(0, 0, 0, 1), SIMD4(0, 0, 0, 0.5), SIMD4(0, 0, 0, 0.375)]
            default: [.zero, SIMD4(0, 0, 0, 0.5), SIMD4(0, 0, 0, 0.125)]
            }
        #expect(layered.drawn(Painter.Layered.self, columns: 3, rows: 1) == wanted)
    }

    @Test
    func `A sheet goes to a texture and back, and a texture is shown from an offset`() {
        let test = Cases.named("flood", columns: 6, rows: 4)
        let box = SIMD4<Int32>(-3, 5, 3, 9)
        var raise = `Shader Tests`.Buffers([UInt8(0)], [box])
        raise.bytes[0] = test.arguments[0]!
        raise.textures = [.init(pixels: [SIMD4<Float>](repeating: .zero, count: 24), columns: 6, rows: 4)]
        raise.run { Painter.Raise($0).run(over: .init(columns: 7, rows: 5)) }
        #expect(raise.textures[0].pixels == Self.halves(test.arguments[0]!))
        var lower = raise
        lower.bytes[0] = [UInt8](repeating: 0, count: raise.bytes[0].count)
        lower.run { Painter.Lower($0).run(over: .init(columns: 7, rows: 5)) }
        #expect(Self.halves(lower.bytes[0]) == raise.textures[0].pixels)

        var shown = `Shader Tests`.Buffers([SIMD4<Float>(2, 1, 0, 0)])
        shown.textures = raise.textures
        let drawn = shown.drawn(Painter.Shown.self, columns: 4, rows: 3)
        for place in drawn.indices { #expect(drawn[place] == raise.textures[0].pixels[(place / 4 + 1) * 6 + place % 4 + 2]) }
    }

    @Test
    func `A patch and a sweep place their corners, and one triangle holds the whole target`() {
        var none = `Shader Tests`.Buffers([Int32(0)])
        #expect((0..<3).map { none.corner(Painter.Whole.self, $0, 0).position } == [SIMD4(-1, 1, 0, 1), SIMD4(3, 1, 0, 1), SIMD4(-1, -3, 0, 1)])

        let size = SIMD4<Float>(20, 10, 0, 0)
        var patch = `Shader Tests`.Buffers([SIMD4<Int32>.zero, SIMD4<Int32>(5, 1, 10, 4)], [Int32(3), 7], [size])
        let corners = (0..<6).map { patch.corner(Painter.Patch.self, $0, 1) }
        let (left, right, top, low): (Float, Float, Float, Float) = (-0.5, 0.5, 0.8, 0)
        #expect(corners.map(\.position.x) == [left, right, left, left, right, right])
        #expect(corners.map(\.position.y) == [top, top, low, low, top, low])
        #expect(corners.allSatisfy { $0.handed.second == SIMD4(5, 1, 0, 0) && $0.handed.flat == SIMD4(7, 10, 0, 0) })

        var patched = `Shader Tests`.Buffers([Int32(0)], [Int32(0)], [Int32(0)], (0..<12).map { Float($0) })
        let read = patched.run { Painter.Patched($0).run(at: SIMD2(7.5, 2.5), .init(second: SIMD4(5, 1, 0, 0), flat: SIMD4(3, 4, 0, 0))) }
        #expect(read == SIMD4(9, 0, 0, 0))

        var sweep = `Shader Tests`.Buffers([SIMD4<Float>.zero, SIMD4<Float>(6.5, 3.25, 2.5, 1.5)], [SIMD4<Int32>.zero, SIMD4<Int32>(5, 1, 10, 4)], [size])
        let swept = (0..<6).map { sweep.corner(Painter.Sweep.self, $0, 1) }
        #expect(swept.map { (($0.position.x + 1) * 10).rounded() } == [7, 15, 7, 7, 15, 15])
        #expect(swept.map { ((1 - $0.position.y) * 5).rounded() } == [2, 2, 5, 5, 2, 5])
        #expect(swept.allSatisfy { $0.handed.first == SIMD4(6.5, 3.25, 2.5, 1.5) && $0.handed.second == SIMD4(5, 1, 0, 0) })
    }
}
