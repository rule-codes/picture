import Picture_ISO_18004
import Testing

enum `Picture ISO 18004 Tests` {}

#if ISO_18004
    extension `Picture ISO 18004 Tests` {
        @Suite
        struct `A symbol is drawn as dots and three framed corner marks` {}
    }

    extension `Picture ISO 18004 Tests`.`A symbol is drawn as dots and three framed corner marks` {
        static let ink = Picture.Color(hex: 0x202020)

        static func symbol() throws -> ISO.`18004`.Symbol {
            try #require(ISO.`18004`.Symbol(Array("https://example.com/a".utf8), level: .high))
        }

        /// The dark modules outside the three corner marks.
        static func dark(_ symbol: ISO.`18004`.Symbol, where kept: (Int, Int) -> Bool = { _, _ in true }) -> Int {
            var count = 0
            for row in 0..<symbol.size {
                for column in 0..<symbol.size where symbol.modules[row][column] && kept(column, row) {
                    let marked = symbol.marks.contains { column >= $0.column && column < $0.column + 7 && row >= $0.row && row < $0.row + 7 }
                    count += marked ? 0 : 1
                }
            }
            return count
        }

        @Test func `every dark module outside the marks is one dot, and each mark is five blocks`() throws {
            let symbol = try Self.symbol()
            let dots = symbol.dots(at: .init([0, 0]), side: 100, ink: Self.ink)
            #expect(dots.count == 15 + Self.dark(symbol))
        }

        @Test func `a bare module is not drawn`() throws {
            let symbol = try Self.symbol()
            let middle = symbol.size / 2
            let dots = symbol.dots(at: .init([0, 0]), side: 100, ink: Self.ink) { column, row in abs(column - middle) < 3 && abs(row - middle) < 3 }
            #expect(dots.count == 15 + Self.dark(symbol) { column, row in !(abs(column - middle) < 3 && abs(row - middle) < 3) })
            #expect(dots.count < 15 + Self.dark(symbol))
        }
    }
#endif
