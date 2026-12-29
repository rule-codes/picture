import Shader
import Testing

@testable import Picture_Shader

@Suite
struct `Shader Tests` {
    static let far = UInt32(bitPattern: -1)

    static let white = SIMD4<Float16>(1, 1, 1, 1)
}

extension `Shader Tests` {
    static let recorded: [(name: String, digest: UInt64)] = [
        ("chain across", 10_426_310_580_292_596_286), ("chain down", 13_131_798_148_627_543_364), ("columns", 13_555_872_218_816_945_725),
        ("composite dodge", 9_822_958_192_242_158_234), ("composite lighter", 9_050_791_658_527_129_646), ("composite luminosity", 6_734_795_515_035_053_524),
        ("composite over", 4_175_046_868_638_379_618), ("composite saturation", 11_200_314_428_638_770_715), ("composite softLight", 7_969_996_380_120_075_837),
        ("copy", 3_473_799_012_210_659_258), ("displaced", 2_272_884_121_617_282_934), ("displacement", 2_258_498_946_255_868_254),
        ("encode", 8_633_060_932_392_186_519), ("flood", 7_456_642_041_127_847_569), ("folding", 13_588_406_409_665_456_445), ("frosted", 10_685_140_692_795_549_166),
        ("gradients", 4_622_996_764_570_382_534),
        ("grain", 16_389_174_555_721_028_586), ("grow", 5_645_151_789_313_102_199), ("lit", 14_927_490_054_436_505_880), ("paint linear", 3_523_526_797_027_089_478),
        ("paint radial", 4_683_665_835_533_343_354), ("paint solid", 17_944_236_179_578_567_671),
        ("pictured", 13_166_041_322_507_508_191),
        ("placed", 16_510_107_228_848_117_171), ("projected 0", 4_359_127_697_827_838_201), ("projected 1", 18_249_343_965_404_790_822),
        ("projected 2", 17_577_756_710_855_310_463), ("projected 3", 15_514_038_974_831_676_416), ("resolve", 11_314_775_057_245_962_723),
        ("rows", 1_839_699_200_565_902_361), ("shrink", 17_662_887_305_849_510_210), ("silhouette", 8_321_853_646_009_812_270),
        ("staged", 3_768_337_907_361_145_028), ("stamp", 6_556_951_237_886_534_662), ("threshold", 3_153_031_692_725_055_713),
        ("warped parted", 17_388_183_382_299_267_306), ("warped scaled", 15_736_026_704_132_432_543),
        ("warped zoomed", 12_905_462_300_629_368_180),
    ]

    static let weighed: [(name: String, sum: Double)] = [
        ("glazed bent", 6.5387), ("glazed body", 5.8819), ("paneGlazed bent", -9.4953),
        ("paneGlazed body", -6.2326), ("paneShadowed", -11.0803), ("shadowed", -2.9309),
        ("warped folded", 3.4728), ("warped seamed", -0.8453), ("warped swirled", -19.0264),
    ]

    static func made(_ name: String) -> (test: `Metal Tests`.Case, buffers: [[UInt8]]) {
        let wide = name.hasPrefix("glazed") || name == "warped folded"
        let test = `Metal Tests`.Cases.named(name, columns: wide ? 170 : 100, rows: wide ? 90 : 60)
        return (test, test.swift())
    }

    @Test
    func `Every kernel has one record`() {
        #expect((Self.recorded.map(\.name) + Self.weighed.map(\.name)).sorted() == `Metal Tests`.Cases.names.sorted())
    }

    @Test(arguments: recorded)
    func `A kernel of plain arithmetic gives in Swift, bit for bit, what was recorded`(name: String, wanted: UInt64) {
        var digest: UInt64 = 0xCBF2_9CE4_8422_2325
        for byte in Self.made(name).buffers.joined() { digest = (digest ^ UInt64(byte)) &* 0x100_0000_01B3 }
        #expect(digest == wanted, "\(name) \(digest)")
    }

    @Test(arguments: weighed)
    func `A kernel that calls the maths library gives in Swift what was recorded, whichever library it is`(name: String, wanted: Double) {
        let (test, buffers) = Self.made(name)
        let sum = test.weighed(buffers)
        #expect((sum - wanted).magnitude < 0x1p-6, "\(name) \(sum)")
    }

    @Test(arguments: [(Float(3), Int32(3)), (-7, -7), (0x1p24, 1 << 24), (.infinity, 1 << 30), (-.infinity, -(1 << 30)), (3e9, 1 << 30), (.nan, -(1 << 30))])
    func `A number becomes a whole one held within two to the thirtieth, and no number the least of them`(value: Float, wanted: Int32) {
        #expect(Painter.whole(value) == wanted)
    }

    @Test
    func `Columns and rows leave a place before the first alone`() {
        let shape = SIMD4<Int32>(2, 2, 4, 0)
        var columns = Buffers([UInt8](repeating: 1, count: 4), [SIMD2<Int16>](repeating: SIMD2(9, 9), count: 4), [shape])
        var rows = Buffers([UInt8](repeating: 1, count: 4), [SIMD2<Int16>](repeating: .zero, count: 4), [Float](repeating: 9, count: 4), [shape])
        for place in [Shader.Place(column: 0, row: Self.far), Shader.Place(column: Self.far, row: 0)] {
            columns.run { Painter.Columns($0).run(at: place) }
            rows.run { Painter.Rows($0).run(at: place) }
        }
        #expect(columns.values(1) == [SIMD2<Int16>](repeating: SIMD2(9, 9), count: 4))
        #expect(rows.values(2) == [Float](repeating: 9, count: 4))
    }

    @Test(arguments: [SIMD4<Int32>(0, 2, 2, 0), SIMD4<Int32>(2, 0, 2, 0), SIMD4<Int32>(65536, 65536, 1, 0), SIMD4<Int32>(2, 2, 2, 0)])
    func `A lattice writes nothing for a place before the first, whatever its size`(size: SIMD4<Int32>) {
        var buffers = Buffers([SIMD4<Float>(repeating: 7)], [SIMD2<UInt64>(1, 2)], [SIMD4<UInt32>.zero], [size])
        buffers.run { Painter.Lattice($0).run(at: .init(column: Self.far, row: 0)) }
        #expect(buffers.values(0) == [SIMD4<Float>(repeating: 7)])
    }

    @Test
    func `A lattice holds the gradient of each cell, row by row and layer by layer`() {
        let size = SIMD4<Int32>(3, 2, 2, 0)
        let origin = SIMD4<UInt32>(5, 7, 11, 0)
        var whole = Buffers([SIMD4<Float>](repeating: .zero, count: 12), [SIMD2<UInt64>(1, 2)], [origin], [size])
        whole.run { Painter.Lattice($0).run(over: .init(columns: 12, rows: 1)) }
        let table: [SIMD4<Float>] = whole.values(0)
        for z in 0..<2 {
            for y in 0..<2 {
                for x in 0..<3 {
                    let place = origin &+ SIMD4(UInt32(x), UInt32(y), UInt32(z), 0)
                    var one = Buffers([SIMD4<Float>.zero], [SIMD2<UInt64>(1, 2)], [place], [SIMD4<Int32>(1, 1, 1, 0)])
                    one.run { Painter.Lattice($0).run(at: .init(column: 0, row: 0)) }
                    #expect(table[(z * 2 + y) * 3 + x] == one.values(0)[0])
                }
            }
        }
        #expect(Set(table).count > 1)
    }

    @Test(arguments: [Int32(1), 2, 3])
    func `A projected sheet without a pixel is its edge colour`(edge: Int32) {
        let box = SIMD4<Int32>(0, 0, 1, 1)
        let map = [SIMD4<Float>(1, 0, 0.5, 0), SIMD4<Float>(0, 1, 0.5, 0), SIMD4<Float>(0, 0, 1, 0), SIMD4<Float>(0, 0.5, 0, 1)]
        var buffers = Buffers(
            [SIMD4<Float16>.zero],
            [box],
            [box],
            [Float(1)],
            [Float(1)],
            [box],
            [SIMD2<Int32>(0, edge)],
            [Self.white],
            [SIMD4<Int32>.zero],
            map
        )
        buffers.run { Painter.Projected($0).run(at: .init(column: 0, row: 0)) }
        #expect(buffers.values(0) == [SIMD4<Float16>(0, 0.5, 0, 1)])
    }

    static let past: [(edge: Int32, reds: SIMD8<Float16>)] = [
        (1, SIMD8(0.25, 0.25, 0.25, 0.25, 0.5, 1, 1, 1)), (2, SIMD8(0.25, 0.5, 1, 0.25, 0.5, 1, 0.25, 0.5)),
        (3, SIMD8(1, 0.5, 0.25, 0.25, 0.5, 1, 1, 0.5)),
    ]

    @Test(arguments: past)
    func `A projected sheet holds, repeats or mirrors its pixels past its edge`(edge: Int32, reds: SIMD8<Float16>) {
        let box = SIMD4<Int32>(0, 0, 8, 1)
        let map = [SIMD4<Float>(1, 0, -2.5, 0), SIMD4<Float>(0, 1, 0.5, 0), SIMD4<Float>(0, 0, 1, 0), SIMD4<Float>.zero]
        let pixels = [SIMD4<Float16>(0.25, 0, 0, 1), SIMD4<Float16>(0.5, 0, 0, 1), SIMD4<Float16>(1, 0, 0, 1)]
        var buffers = Buffers(
            [SIMD4<Float16>](repeating: .zero, count: 8),
            [box],
            [box],
            [Float](repeating: 1, count: 8),
            [Float(1)],
            [box],
            [SIMD2<Int32>(0, edge)],
            pixels,
            [SIMD4<Int32>(0, 0, 3, 1)],
            map
        )
        buffers.run { Painter.Projected($0).run(over: .init(columns: 8, rows: 1)) }
        #expect((buffers.values(0) as [SIMD4<Float16>]).map(\.x) == reds.indices.map { reds[$0] })
    }

    @Test(arguments: [(Int32(16), Int32(7), Int32(16)), (0, 100, 3433)])
    func `A stage names the tile a pixel is in, and holds a tile without a side`(side: Int32, columns: Int32, wanted: Int32) {
        var buffers = Buffers([SIMD4<Int32>.zero, SIMD4(-10, 20, 90, 90), .zero, .zero, SIMD4(0, side, columns, 0)])
        #expect(buffers.run { Painter.Stage($0, 0).tile(23, 54) } == wanted)
    }

    @Test(arguments: [Float.infinity, .nan, 1e20])
    func `A fold into segments no whole number holds is drawn`(segments: Float) {
        let box = SIMD4<Int32>(0, 0, 2, 2)
        let values = [SIMD4<Float>(1, 0, 0, 0), SIMD4<Float>(0, 1, 0, 0), SIMD4<Float>(1, 0, 0, 0), SIMD4<Float>(0, 1, 0, 0), SIMD4<Float>(0, segments, 1, 0)]
        var buffers = Buffers(
            [SIMD4<Float16>](repeating: Self.white, count: 4),
            [box],
            [SIMD4<Float16>](repeating: .zero, count: 4),
            [box],
            [SIMD4<Int32>(4, 0, 0, 0)],
            values
        )
        buffers.run { Painter.Warp($0).run(over: .init(columns: 2, rows: 2)) }
        #expect((buffers.values(2) as [SIMD4<Float16>]).allSatisfy { $0.x.isFinite })
    }
}
