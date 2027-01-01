import Shader
import Testing

@testable import Picture_Shader

extension `Shader Tests` {
    @Suite
    struct `Painter.Resolve Tests` {
        typealias Cases = `Metal Tests`.Cases

        static let columns = 40
        static let rows = 30

        static func words(_ child: [SIMD4<Float>], modes: SIMD4<Int32>, mask: Int32, grains: Int32, opacity: Float) -> [SIMD4<Float>] {
            var words = child
            words[1] = Cases.words(modes)
            words[12] = SIMD4(0.9, 0.15, 0, 0)
            words[13] = SIMD4(3.1, 0.08, 0, 0)
            words[18] = Cases.words(SIMD4(mask, grains, 0, 0))
            words[19] = SIMD4(opacity, 0, 0, 0)
            return words
        }

        static func drawn(mode: SIMD4<Int32>, mask: Int32, grains: Int32) -> (fold: [UInt8], resolve: [UInt8]) {
            let bound = Buffers(Cases.named("folding", columns: columns, rows: rows), Array(0...9))
            let child: [SIMD4<Float>] = bound.values(8)
            let area = Cases.box(columns, rows)
            let inner: SIMD4<Int32> = bound.values(7)[0]

            var folding = bound
            folding.bytes[8] = Buffers(words(child, modes: mode, mask: mask, grains: grains, opacity: 0.8)).bytes[0]
            folding.run { arguments in
                for row in 0..<UInt32(rows) {
                    for column in 0..<UInt32(columns) { Painter.Folding(arguments).run(at: .init(column: column, row: row)) }
                }
            }

            let parent = words(child, modes: mode, mask: 0, grains: grains, opacity: 0.8)
            let pass = words(child, modes: SIMD4(3, 0, 0, 1), mask: mask, grains: 0, opacity: 1)
            var resolve = Buffers(
                bound.values(0) as [SIMD4<Float16>],
                bound.values(6) as [Float],
                [area, area, inner, SIMD4(1, 1, 0, 0)],
                parent,
                pass
            )
            let unread = [[UInt8]](repeating: [0, 0, 0, 0], count: 7)
            resolve.bytes += [bound.bytes[3]] + unread + [bound.bytes[4]] + unread + [bound.bytes[5]]
            resolve.run { arguments in
                for row in 0..<UInt32(rows) {
                    for column in 0..<UInt32(columns) { Painter.Resolve(arguments).run(at: .init(column: column, row: row)) }
                }
            }
            return (folding.bytes[0], resolve.bytes[0])
        }

        @Test(arguments: `Metal Tests`.Cases.modes.map(\.1), [Int32(0), 1])
        func `A resolve of one pass puts down, bit for bit, what folding it puts down, with grains`(mode: SIMD4<Int32>, mask: Int32) {
            let bare = Self.drawn(mode: mode, mask: mask, grains: 0)
            #expect(bare.fold == bare.resolve)
            for grains: Int32 in 1...4 {
                let drawn = Self.drawn(mode: mode, mask: mask, grains: grains)
                #expect(drawn.fold == drawn.resolve, "\(grains) grains")
                #expect(drawn.fold != bare.fold, "\(grains) grains")
            }
        }
    }
}
