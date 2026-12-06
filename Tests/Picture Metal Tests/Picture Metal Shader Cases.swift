#if Metal && canImport(Metal)
    import Picture_Shader
    import Shader
    import Threefry

    extension `Metal Tests` {
        /// Numbers drawn from a seed.
        struct Random {
            var generator = Threefry.Generator(key: .init(17, 4))

            mutating func unit() -> Float { generator.unit() }

            mutating func float(_ range: ClosedRange<Float>) -> Float {
                range.lowerBound + (range.upperBound - range.lowerBound) * unit()
            }

            mutating func sheet(_ count: Int) -> [SIMD4<Float16>] {
                (0..<count).map { _ in
                    let alpha = unit() < 0.1 ? 0 : unit() < 0.2 ? 1 : unit()
                    return SIMD4<Float16>(SIMD4(unit() * alpha * 1.1, unit() * alpha, unit() * alpha, alpha))
                }
            }

            /// Shares, many of them none and many one.
            mutating func shares(_ count: Int) -> [Float] {
                (0..<count).map { _ in Swift.min(Swift.max(unit() * 1.6 - 0.3, 0), 1) }
            }

            mutating func color() -> SIMD4<Float> {
                let alpha = unit()
                return SIMD4(unit() * alpha, unit() * alpha, unit() * alpha, alpha)
            }
        }

        /// Every kernel over random memory.
        enum Cases {
            static let modes: [(String, SIMD4<Int32>)] = [
                ("over", SIMD4(3, 0, 1, 0)), ("lighter", SIMD4(12, 0, 0, 0)), ("softLight", SIMD4(3, 9, 1, 0)),
                ("luminosity", SIMD4(9, 15, 0, 0)), ("dodge", SIMD4(11, 6, 1, 0)), ("saturation", SIMD4(5, 13, 0, 0)),
            ]

            static let names: [String] =
                [
                    "grain", "gradients", "displacement", "displaced", "stamp", "placed", "copy", "flood", "paint solid", "paint linear",
                    "paint radial", "pictured", "folding", "resolve", "chain across", "chain down", "threshold", "shrink", "grow", "encode",
                    "warped parted", "warped zoomed", "warped scaled", "warped swirled", "warped folded", "warped seamed", "projected 0", "projected 1", "projected 2", "projected 3", "staged",
                    "lit", "silhouette", "columns", "rows", "frosted", "shadowed", "paneShadowed", "paneGlazed bent", "paneGlazed body", "glazed bent",
                    "glazed body",
                ] + modes.map { "composite " + $0.0 }

            static let left = -70
            static let top = 31

            static func box(_ columns: Int, _ rows: Int, _ x: Int = left, _ y: Int = top) -> SIMD4<Int32> {
                SIMD4(Int32(x), Int32(y), Int32(x + columns), Int32(y + rows))
            }

            static func named(_ whole: String, columns: Int, rows: Int) -> Case {
                let parts = whole.split(separator: " ").map(String.init)
                let name = parts[0]
                let kind = parts.count > 1 ? parts[1] : ""
                var random = Random()
                let count = columns * rows
                let area = box(columns, rows)
                let inner = box(columns - 9, rows - 7, left + 4, top + 3)
                let innerCount = (columns - 9) * (rows - 7)
                let across = SIMD4<Float>(0.93, 0.21, 3.7, 0)
                let down = SIMD4<Float>(-0.21, 0.93, 5.3, 0)
                /// To a sheet whose box is `area`, from its corner.
                let acrossIn = SIMD4<Float>(0.93, 0.21, 60, 0)
                let downIn = SIMD4<Float>(-0.21, 0.93, -40, 0)
                let mode = modes.first { $0.0 == kind }?.1 ?? SIMD4(3, 0, 1, 0)
                let seeds = SIMD4<UInt64>(11, 12, 13, 14)
                func canvas<Kernel: Shader.Kernel>(_ kernel: Kernel.Type) -> Case {
                    var test = Case(name, kernel, columns: columns, rows: rows)
                    test.bind(0, random.sheet(count))
                    test.bind(1, area)
                    return test
                }
                func displacing(_ test: inout Case, _ first: Int) {
                    test.bind(first, across)
                    test.bind(first + 1, down)
                    test.bind(first + 2, SIMD4<Float>(1.02, -0.23, -2.5, 0))
                    test.bind(first + 3, SIMD4<Float>(0.23, 1.02, -6.3, 0))
                    test.bind(first + 4, SIMD4<Float>(0.07, 5.5, 1.3, 0))
                    test.bind(first + 5, seeds)
                    let origin = SIMD4<UInt32>(0, 0, 0, 0)
                    for table in (0..<2) {
                        var made: [SIMD4<Float>] = []
                        var block = Case("gradients", Painter.Lattice.self, columns: 8 * 8 * 3, rows: 1)
                        block.bind(0, [SIMD4<Float>](repeating: .zero, count: 8 * 8 * 3))
                        block.bind(1, table == 0 ? SIMD2<UInt64>(11, 12) : SIMD2<UInt64>(13, 14))
                        block.bind(2, origin)
                        block.bind(3, SIMD4<Int32>(8, 8, 3, 0))
                        made = block.swift()[0].withUnsafeBytes { unsafe [SIMD4<Float>]($0.bindMemory(to: SIMD4<Float>.self)) }
                        test.bind(first + 6 + table, made)
                    }
                    test.bind(first + 8, [origin, origin])
                    test.bind(first + 9, [SIMD4<Int32>(8, 8, 3, 0), SIMD4<Int32>(8, 8, 3, 0)])
                }
                func child(_ modes: SIMD4<Int32>, mask: Int32, grains: Int32) -> [SIMD4<Float>] {
                    func words(_ vector: SIMD4<Int32>) -> SIMD4<Float> {
                        SIMD4<Float>(
                            Float(bitPattern: UInt32(bitPattern: vector[0])),
                            Float(bitPattern: UInt32(bitPattern: vector[1])),
                            Float(bitPattern: UInt32(bitPattern: vector[2])),
                            Float(bitPattern: UInt32(bitPattern: vector[3]))
                        )
                    }
                    func seed(_ first: UInt64, _ second: UInt64) -> SIMD4<Float> {
                        SIMD4<Float>(
                            Float(bitPattern: UInt32(truncatingIfNeeded: first)),
                            Float(bitPattern: UInt32(truncatingIfNeeded: first >> 32)),
                            Float(bitPattern: UInt32(truncatingIfNeeded: second)),
                            Float(bitPattern: UInt32(truncatingIfNeeded: second >> 32))
                        )
                    }
                    return [
                        words(inner), words(modes), acrossIn, downIn, words(inner), acrossIn, downIn, words(area), across, down,
                        SIMD4(1.1, 0.2, 0, 0), SIMD4(2.3, 0.1, 0, 0), .zero, .zero,
                        seed(5, 6), seed(7, 8), seed(0, 0), seed(0, 0), words(SIMD4(mask, grains, 0, 0)), SIMD4(0.8, 0, 0, 0),
                    ]
                }
                switch name {
                case "grain":
                    var test = canvas(Painter.Grain.self)
                    test.bind(2, across)
                    test.bind(3, down)
                    test.bind(4, (0..<4).map { SIMD4<Float>($0 == 3 ? 0 : 0.7 + Float($0) * 1.3, 0.04 + random.unit() * 0.2, 0, 0) })
                    test.bind(5, (0..<4).map { SIMD2<UInt64>(UInt64($0) &* 0x9E37_79B9_7F4A_7C15, 77) })
                    test.bind(6, Int32(4))
                    test.crossed = 0.005
                    return test

                case "gradients":
                    var test = Case(name, Painter.Lattice.self, columns: count, rows: 1)
                    test.bind(0, [SIMD4<Float>](repeating: .zero, count: count))
                    test.bind(1, SIMD2<UInt64>(11, 12))
                    test.bind(2, SIMD4<UInt32>(0xFFFF_FFF0, 3, 9, 0))
                    test.bind(3, SIMD4<Int32>(Int32(columns), Int32(rows), 1, 0))
                    return test

                case "displacement":
                    var test = Case(name, Painter.Displacing.self, columns: columns, rows: rows)
                    test.bind(0, random.sheet(innerCount))
                    test.bind(1, inner)
                    test.bind(2, [SIMD4<Float16>](repeating: .zero, count: count))
                    test.bind(3, area)
                    displacing(&test, 4)
                    test.written = [2]
                    return test

                case "displaced":
                    var test = canvas(Painter.Displaced.self)
                    test.bind(2, area)
                    test.bind(3, random.sheet(innerCount))
                    test.bind(4, inner)
                    test.bind(5, random.shares(innerCount))
                    test.bind(6, inner)
                    test.bind(7, mode)
                    test.bind(8, Float(0.9))
                    test.bind(9, inner)
                    displacing(&test, 10)
                    return test

                case "composite":
                    var test = canvas(Painter.Composite.self)
                    test.bind(2, area)
                    test.bind(3, random.sheet(innerCount))
                    test.bind(4, inner)
                    test.bind(5, random.shares(innerCount))
                    test.bind(6, inner)
                    test.bind(7, mode)
                    test.bind(8, Float(0.9))
                    return test

                case "stamp":
                    var test = canvas(Painter.Stamp.self)
                    test.bind(2, area)
                    test.bind(3, random.shares(innerCount))
                    test.bind(4, inner)
                    test.bind(5, random.color())
                    test.bind(6, random.shares(innerCount))
                    test.bind(7, inner)
                    test.bind(8, mode)
                    test.bind(9, Float(0.9))
                    return test

                case "placed":
                    var test = canvas(Painter.Placed.self)
                    test.bind(2, area)
                    test.bind(3, random.shares(innerCount))
                    test.bind(4, inner)
                    test.bind(5, random.sheet(innerCount))
                    test.bind(6, random.shares(innerCount))
                    test.bind(7, inner)
                    test.bind(8, mode)
                    test.bind(9, Float(0.9))
                    test.bind(10, inner)
                    test.bind(11, acrossIn)
                    test.bind(12, downIn)
                    return test

                case "copy":
                    var test = canvas(Painter.Copy.self)
                    test.bind(2, random.sheet(innerCount))
                    test.bind(3, inner)
                    return test

                case "flood":
                    var test = Case(name, Painter.Flood.self, columns: count, rows: 1)
                    test.bind(0, random.sheet(count))
                    test.bind(1, random.color())
                    test.bind(2, Int32(count - 3))
                    return test

                case "paint":
                    var test = canvas(Painter.Paint.self)
                    test.bind(2, area)
                    test.bind(3, random.shares(count))
                    test.bind(4, random.shares(innerCount))
                    test.bind(5, inner)
                    test.bind(6, SIMD4<Int32>(kind == "solid" ? 0 : kind == "linear" ? 1 : 2, 1, 4, 0))
                    test.bind(7, kind == "solid" ? random.color() : SIMD4<Float>(0.01, 0.002, 0.1, 0))
                    test.bind(8, SIMD4<Float>(0.003, 0.008, 0.2, 0))
                    let bounds: [Float] = [0.1, 0.3, 0.3, 0.9]
                    test.bind(9, bounds)
                    test.bind(10, [0, 1 / (bounds[1] - bounds[0]), Float.infinity, 1 / (bounds[3] - bounds[2])])
                    test.bind(11, (0..<4).map { _ in random.color() })
                    return test

                case "pictured":
                    var test = canvas(Painter.Pictured.self)
                    test.bind(2, area)
                    test.bind(3, random.shares(count))
                    test.bind(4, random.shares(innerCount))
                    test.bind(5, inner)
                    test.bind(6, Int32(1))
                    test.bind(7, random.sheet(innerCount))
                    test.bind(8, inner)
                    test.bind(9, acrossIn)
                    test.bind(10, downIn)
                    return test

                case "folding":
                    var test = canvas(Painter.Folding.self)
                    test.bind(2, area)
                    test.bind(3, random.sheet(innerCount))
                    test.bind(4, random.sheet(innerCount))
                    test.bind(5, random.shares(count))
                    test.bind(6, random.shares(innerCount))
                    test.bind(7, inner)
                    test.bind(8, child(SIMD4(3, 0, 0, 1), mask: 1, grains: 2))
                    test.bind(9, Int32(1))
                    test.crossed = 0.005
                    return test

                case "chain":
                    var test = Case(name, Painter.Chain.self, columns: columns, rows: rows)
                    test.bind(0, random.sheet(innerCount))
                    test.bind(1, [SIMD4<Float16>](repeating: .zero, count: count))
                    test.bind(2, SIMD4<Int32>(Int32(columns), Int32(rows), kind == "down" ? 1 : 0, 7))
                    test.bind(3, (0..<7).map { Int32($0 * 2 - 6) })
                    test.bind(4, (0..<7).map { 1 / Float($0 + 1) })
                    test.bind(5, area)
                    test.bind(6, inner)
                    test.written = [1]
                    return test

                case "threshold":
                    var test = Case(name, Painter.Threshold.self, columns: count, rows: 1)
                    test.bind(0, random.sheet(count))
                    test.bind(1, Int32(count - 3))
                    test.bind(2, SIMD2<Float>(0.4, 0.2))
                    return test

                case "shrink":
                    var test = Case(name, Painter.Shrink.self, columns: columns / 4 + 2, rows: rows / 3 + 2)
                    test.bind(0, random.sheet(count))
                    test.bind(1, area)
                    test.bind(2, [SIMD4<Float16>](repeating: .zero, count: test.columns * test.rows))
                    test.bind(3, SIMD4<Int32>(Int32(left - 3), Int32(top - 2), Int32(test.columns), Int32(test.rows)))
                    test.bind(4, SIMD2<Int32>(4, 3))
                    test.written = [2]
                    return test

                case "grow":
                    var test = Case(name, Painter.Grow.self, columns: columns, rows: rows)
                    let (across, down) = (columns / 4 + 2, rows / 3 + 2)
                    test.bind(0, random.sheet(across * down))
                    test.bind(1, SIMD4<Int32>(Int32(left - 3), Int32(top - 2), Int32(across), Int32(down)))
                    test.bind(2, SIMD2<Int32>(4, 3))
                    test.bind(3, [SIMD4<Float16>](repeating: .zero, count: count))
                    test.bind(4, area)
                    test.written = [3]
                    return test

                case "encode":
                    var test = Case(name, Painter.Encode.self, columns: count, rows: 1)
                    test.bind(0, random.sheet(count))
                    test.bind(1, [UInt32](repeating: 0, count: count))
                    test.bind(
                        2,
                        (0..<255).map { number -> Float in
                            let x = (Float(number) + 0.5) / 255
                            return x * x
                        }
                    )
                    test.bind(3, Int32(count))
                    test.written = [1]
                    return test

                case "warped":
                    var test = Case(name, Painter.Warp.self, columns: columns, rows: rows)
                    test.bind(0, random.sheet(innerCount))
                    test.bind(1, inner)
                    test.bind(2, [SIMD4<Float16>](repeating: .zero, count: count))
                    test.bind(3, area)
                    let kinds = ["parted", "zoomed", "scaled", "swirled", "folded", "seamed"]
                    test.bind(4, SIMD4<Int32>(Int32(kinds.firstIndex(of: kind) ?? 0), 9, 1, 0))
                    var values = [SIMD4<Float>](repeating: SIMD4(1.5, -2.25, 0.75, 3.1), count: 7)
                    if kind == "zoomed" || kind == "scaled" { values[0] = SIMD4(20, 60, kind == "zoomed" ? 0.12 : 0.93, 0) }
                    if kinds.firstIndex(of: kind) ?? 0 >= 3 {
                        // Into the effect's space about a centre and back, and its radius and turn, or its sectors.
                        values = [
                            SIMD4(0.9, 0.1, -60, 0), SIMD4(-0.1, 0.9, -40, 0), SIMD4(1.0975, -0.122, 60, 0), SIMD4(0.122, 1.0975, 40, 0),
                            kind == "swirled" ? SIMD4(45, 2.5, 0, 0) : SIMD4(0.3, 6, 1.2, 3), random.color(), random.color(),
                        ]
                        test.crossed = kind == "swirled" ? 0 : 0.02
                    }
                    test.bind(5, values)
                    test.written = [2]
                    return test

                case "projected":
                    var test = canvas(Painter.Projected.self)
                    test.bind(2, area)
                    test.bind(3, random.shares(count))
                    test.bind(4, random.shares(innerCount))
                    test.bind(5, inner)
                    test.bind(6, SIMD2<Int32>(1, Int32(kind) ?? 0))
                    test.bind(7, random.sheet(40 * 30))
                    test.bind(8, box(40, 30))
                    test.bind(9, [SIMD4<Float>(0.31, 0.02, -12, 0), SIMD4<Float>(-0.04, 0.4, -5, 0), SIMD4<Float>(0.001, -0.0007, 1, 0), random.color()])
                    return test

                case "staged", "lit", "silhouette", "frosted", "columns", "rows":
                    return staged(name, columns: columns, rows: rows, &random)

                case "shadowed":
                    var test = Case(name, Painter.Shadowed.self, columns: columns, rows: rows)
                    test.bind(0, random.sheet(count))
                    test.bind(1, stage(area, inner: inner))
                    test.bind(2, (0..<(4 * count)).map { _ in random.float(-3...6) })
                    test.bind(3, area)
                    test.bind(4, random.color())
                    test.bind(5, SIMD4<Float>(0.7, 1.5, 0.4, -0.6))
                    test.bind(6, random.shares(innerCount))
                    return test

                case "paneShadowed", "paneGlazed", "glazed":
                    var test = glass(name, body: kind == "body", columns: columns, rows: rows, &random)
                    test.crossed = 0.001
                    return test

                default:
                    var test = canvas(Painter.Resolve.self)
                    test.bind(1, random.shares(innerCount))
                    test.bind(2, [area, area, inner, SIMD4<Int32>(5, 1, 0, 0)])
                    test.bind(3, child(SIMD4(3, 0, 0, 0), mask: 0, grains: 1))
                    test.bind(
                        4,
                        child(SIMD4(0, 0, 1, 0), mask: 0, grains: 0) + child(SIMD4(3, 0, 0, 1), mask: 1, grains: 0)
                            + child(SIMD4(12, 0, 0, 1), mask: 0, grains: 2) + child(SIMD4(3, 9, 0, 0), mask: 0, grains: 0)
                            + child(SIMD4(6, 0, 0, 0), mask: 1, grains: 1) + child(SIMD4(3, 0, 0, 0), mask: 0, grains: 0)
                            + child(SIMD4(3, 0, 0, 0), mask: 0, grains: 0) + child(SIMD4(3, 0, 0, 0), mask: 0, grains: 0)
                    )
                    for number in (0..<8) {
                        test.bind(5 + number, random.sheet(number < 5 ? innerCount : 1))
                        test.bind(13 + number, random.sheet(number < 5 ? innerCount : 1))
                        test.bind(21 + number, random.shares(number < 5 ? count : 1))
                    }
                    test.crossed = 0.005
                    return test
                }
            }

            static func words(_ vector: SIMD4<Int32>) -> SIMD4<Float> {
                SIMD4<Float>(
                    Float(bitPattern: UInt32(bitPattern: vector[0])),
                    Float(bitPattern: UInt32(bitPattern: vector[1])),
                    Float(bitPattern: UInt32(bitPattern: vector[2])),
                    Float(bitPattern: UInt32(bitPattern: vector[3]))
                )
            }

            /// What every kernel of a scene reads, in tiles of 16.
            static func stage(_ area: SIMD4<Int32>, inner: SIMD4<Int32>) -> [SIMD4<Float>] {
                let tiles = (area.z - area.x + 15) / 16
                return [
                    words(area), words(area), words(inner), words(inner), words(SIMD4(4, 16, tiles, 1)), SIMD4(0.95, 0, 12, 0),
                    SIMD4(0.2, 0.3, 0.4, 1), SIMD4(0.98, 0.1, -0.1, 0.98), SIMD4(0.1, 0.12, 0.15, 0.2), SIMD4(0.4, 0.45, 0.5, 2),
                    SIMD4(0.8, 0.85, 0.9, 0),
                ]
            }

            /// Random triangles, each of `stride` vectors, in every tile's list.
            static func facets(_ count: Int, stride: Int, columns: Int, rows: Int, _ random: inout Random) -> (rows: [SIMD4<Float>], offsets: [Int32], numbers: [Int32]) {
                var made: [SIMD4<Float>] = []
                for _ in 0..<count {
                    let x = random.float(-20...Float(columns))
                    let y = random.float(-20...Float(rows))
                    for _ in 0..<3 {
                        made.append(SIMD4(x + random.float(-40...60), y + random.float(-40...60), random.unit(), 0.7 + random.unit()))
                    }
                    for corner in (0..<3) {
                        made.append(SIMD4(random.float(-0.4...0.4), random.float(-0.4...0.4), 1, corner == 0 ? Float(Int(random.unit() * 3) - 1) : 0))
                    }
                    if stride == 7 { made.append(random.color()) }
                }
                let tiles = ((columns + 15) / 16) * ((rows + 15) / 16)
                let offsets = (0...tiles).map { Int32($0 * count) }
                return (made, offsets, (0..<tiles).flatMap { _ in (0..<count).map(Int32.init) })
            }

            static func staged(_ name: String, columns: Int, rows: Int, _ random: inout Random) -> Case {
                let count = columns * rows
                let area = box(columns, rows)
                let inner = box(columns - 9, rows - 7, left + 4, top + 3)
                let innerCount = (columns - 9) * (rows - 7)
                let stage = stage(area, inner: inner)
                switch name {
                case "staged":
                    var test = Case(name, Painter.Staged.self, columns: columns, rows: rows)
                    let facets = facets(24, stride: 7, columns: columns, rows: rows, &random)
                    test.bind(0, random.sheet(count))
                    test.bind(1, stage)
                    test.bind(2, facets.rows)
                    test.bind(3, facets.offsets)
                    test.bind(4, facets.numbers)
                    // A sheen of exponent 0 needs no power.
                    test.bind(5, [SIMD4<Float>(0.3, 0.2, 0.9, 1), SIMD4(0, 0, 0, 4), SIMD4(-0.3, 0.6, 0.7, 0.9), SIMD4(0, 0, 1, 3)])
                    test.bind(6, [Float(0.1), 0.3, 0.3, 0.9])
                    test.bind(7, [Float(0), 5, .infinity, 1 / 0.6])
                    test.bind(8, (0..<4).map { _ in random.color() })
                    test.bind(9, random.shares(innerCount))
                    return test

                case "lit":
                    var test = Case(name, Painter.Lit.self, columns: columns, rows: rows)
                    test.bind(0, random.sheet(count))
                    test.bind(1, stage)
                    test.bind(
                        2,
                        (0..<20).flatMap { number in
                            [SIMD4<Float>(random.float(0...Float(columns)), random.float(0...Float(rows)), 0.03, Float(number % 2)), random.color()]
                        }
                    )
                    let tiles = ((columns + 15) / 16) * ((rows + 15) / 16)
                    test.bind(3, (0...tiles).map { Int32($0 * 20) })
                    test.bind(4, (0..<tiles).flatMap { _ in (0..<20).map(Int32.init) })
                    test.bind(5, random.shares(innerCount))
                    return test

                case "silhouette":
                    var test = Case(name, Painter.Silhouette.self, columns: columns * 2, rows: rows * 2)
                    test.bind(0, [UInt8](repeating: 7, count: count * 4))
                    test.bind(1, stage)
                    for (first, stride) in [(2, 6), (5, 7)] {
                        let facets = facets(12, stride: stride, columns: columns, rows: rows, &random)
                        test.bind(first, facets.rows)
                        test.bind(first + 1, facets.offsets)
                        test.bind(first + 2, facets.numbers)
                    }
                    test.bind(8, box(columns, rows, left - 5, top + 3))
                    return test

                case "columns", "rows":
                    let shape = SIMD4<Int32>(Int32(columns), Int32(rows), 12, 0)
                    let inner = (0..<count).map { number -> UInt8 in
                        let (x, y) = (number % columns - columns / 2, number / columns - rows / 2)
                        return x * x + 3 * y * y < rows * rows / 2 ? 1 : 0
                    }
                    var test = Case("columns", Painter.Columns.self, columns: columns, rows: rows)
                    test.bind(0, inner)
                    test.bind(1, [SIMD2<Int16>](repeating: .zero, count: count))
                    test.bind(2, shape)
                    test.written = [1]
                    guard name == "rows" else { return test }
                    let found = test.swift()[0]
                    var next = Case(name, Painter.Rows.self, columns: columns, rows: rows)
                    next.bind(0, inner)
                    next.arguments[1] = found
                    next.bind(2, [Float](repeating: 0, count: count))
                    next.bind(3, shape)
                    next.written = [2]
                    return next

                default:
                    var test = Case(name, Painter.Frosted.self, columns: columns / 4, rows: rows / 4)
                    test.bind(0, random.sheet(innerCount))
                    test.bind(1, inner)
                    test.bind(2, [SIMD4<Float16>](repeating: .zero, count: test.columns * test.rows))
                    test.bind(3, [area, inner, SIMD4<Int32>(Int32(test.columns), Int32(test.rows), 4, 1)])
                    test.written = [2]
                    return test
                }
            }

            /// A glass's ten vectors: tint, tone, body, centre, the map to the raster, tree, indices.
            static func model(body: Bool) -> [SIMD4<Float>] {
                [
                    SIMD4(0.08, 0.1, 0.12, 0.2), SIMD4(1.1, 0.9, 0.3, 0.6), SIMD4(-0.22, body ? 1 : 0, 0.4, 0.6), SIMD4(0.1, -0.2, 0, -1.2),
                    SIMD4(10, 0, 0, 60), SIMD4(0, -10, 0, 45), SIMD4(0, 0, 0.01, 1), SIMD4(0, 0, 1e-4, 0), SIMD4(1.5, 1.53, 1.47, 1),
                    SIMD4(0, 0, 0, 0),
                ]
            }

            /// The spectra: 32 indices from the shortest wavelength's to the longest's, their weights, and for each count
            /// where its wavelengths begin.
            static func spectra(_ test: inout Case, _ first: Int) {
                test.bind(first, (0..<64).map { Float(1.53) - 0.06 * Float($0 % 32) / 31 })
                test.bind(first + 1, (0..<64).map { SIMD4<Float>(Float($0 % 3) / 2, 0.5, Float(2 - $0 % 3) / 2, 1) / 8 })
                test.bind(first + 2, (0...32).map { SIMD2<Int32>(0, Int32($0)) })
            }

            /// Lights of the studio: one with bars.
            static let lights: [SIMD4<Float>] = [
                SIMD4(3, 2.8, 2.5, 0.05), SIMD4(0, 0.6, 0.8, 0.5), SIMD4(1, 0, 0, 0.3), SIMD4(0, 0.8, -0.6, 1), SIMD4(3, 2, 0.02, 0),
            ]

            static func glass(_ name: String, body: Bool, columns: Int, rows: Int, _ random: inout Random) -> Case {
                glassed(name, body: body, columns: columns, rows: rows, &random)
            }

            static func glassed(_ name: String, body: Bool, columns: Int, rows: Int, _ random: inout Random) -> Case {
                let count = columns * rows
                let area = box(columns, rows)
                var stage = stage(area, inner: area)
                stage[9].w = 1
                let small = (columns / 2 + 2) * (rows / 2 + 2)
                let levels = [area, area, SIMD4<Int32>(Int32(columns / 2 + 2), Int32(rows / 2 + 2), 2, 1)]
                if name == "glazed" {
                    var test = Case(name, Painter.Glazed.self, columns: columns, rows: rows)
                    test.bind(0, random.sheet(count))
                    test.bind(1, stage)
                    // A pyramid seen from the front, its triangles as the raster shows them and as solids.
                    let corners: [SIMD4<Float>] = [SIMD4(-3, -2, -1, 0), SIMD4(3, -2, -1, 0), SIMD4(0, 3, -1, 0), SIMD4(0, 0, 2, 0)]
                    let faces = [(0, 1, 3), (1, 2, 3), (2, 0, 3), (0, 2, 1)]
                    var shown: [SIMD4<Float>] = []
                    var solids: [SIMD4<Float>] = []
                    for (number, face) in faces.enumerated() {
                        let points = [corners[face.0], corners[face.1], corners[face.2]]
                        let a = points[1] - points[0]
                        let b = points[2] - points[0]
                        var normal = SIMD4<Float>(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x, 0)
                        normal /= SIMD4(repeating: (normal * normal).sum().squareRoot())
                        for point in points { shown.append(SIMD4(60 + 10 * point.x - Float(left), 45 - 10 * point.y - Float(top), 0.5 - point.z * 0.1, 1)) }
                        shown += [SIMD4(normal.x, normal.y, normal.z, 0), SIMD4(normal.x, normal.y, normal.z, Float(number)), SIMD4(normal.x, normal.y, normal.z, 0)]
                        solids += points + [normal, normal, normal]
                    }
                    let tiles = ((columns + 15) / 16) * ((rows + 15) / 16)
                    test.bind(2, shown)
                    test.bind(3, (0...tiles).map { Int32($0 * 4) })
                    test.bind(4, (0..<tiles).flatMap { _ in (0..<4).map(Int32.init) })
                    let opaque = facets(3, stride: 7, columns: columns, rows: rows, &random)
                    test.bind(5, opaque.rows)
                    test.bind(6, opaque.offsets)
                    test.bind(7, opaque.numbers)
                    test.bind(8, model(body: body))
                    test.bind(9, [SIMD4<Float>(-3, -2, -1, 0), SIMD4<Float>(3, 3, 2, 4)])
                    test.bind(10, solids)
                    spectra(&test, 11)
                    test.bind(14, lights)
                    test.bind(15, random.shares(count))
                    test.bind(16, random.sheet(count))
                    test.bind(17, random.sheet(small))
                    test.bind(21, levels)
                    return test
                }
                var test =
                    name == "paneShadowed"
                    ? Case(name, Painter.PaneShadowed.self, columns: columns, rows: rows) : Case(name, Painter.PaneGlazed.self, columns: columns, rows: rows)
                test.bind(0, random.sheet(count))
                test.bind(1, stage)
                // A ball and a rounded box joined.
                let region: [SIMD4<Float>] = [SIMD4(0, 0, 0, 0), SIMD4(2, -1, 3, 0), SIMD4(1, 0.5, 0, 0), SIMD4(-1, 1, 2.5, 1.5), SIMD4(4, 0.8, 0, 0), .zero]
                test.bind(2, region)
                func words(_ vector: SIMD4<Int32>) -> SIMD4<Float> {
                    SIMD4<Float>(
                        Float(bitPattern: UInt32(bitPattern: vector[0])),
                        Float(bitPattern: UInt32(bitPattern: vector[1])),
                        Float(bitPattern: UInt32(bitPattern: vector[2])),
                        Float(bitPattern: UInt32(bitPattern: vector[3]))
                    )
                }
                test.bind(3, [SIMD4<Float>(0.1, 0.01, -6, 0), SIMD4(-0.01, 0.1, -4.5, 0), SIMD4(0.6, 1.2, 3, 10), words(SIMD4(3, 0, 0, 0))])
                if name == "paneShadowed" {
                    test.bind(4, SIMD4<Float>(0.05, 0.05, 0.1, 1))
                    test.bind(5, SIMD4<Float>(0.6, 0.8, 0.4, -0.3))
                    test.bind(6, random.shares(count))
                    return test
                }
                test.bind(4, model(body: body))
                spectra(&test, 5)
                test.bind(8, lights)
                test.bind(9, random.shares(count))
                test.bind(10, random.sheet(count))
                test.bind(11, random.sheet(small))
                test.bind(12, levels)
                test.bind(13, area)
                return test
            }

        }
    }
#endif
