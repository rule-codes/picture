#if WebGPU
    import Picture
    import Testing

    @testable import Picture_CPU
    @testable import Picture_WebGPU

    @Suite
    struct `Picture.Renderer.WebGPU.element Tests` {
        typealias WebGPU = Picture.Renderer.WebGPU

        @Test
        func `An element is given at its index, and none outside the list`() throws {
            #expect(try WebGPU.element(0, of: [7, 8]) == 7)
            #expect(try WebGPU.element(1, of: [7, 8]) == 8)
            for index in [-1, 2, .max] { #expect(throws: Picture.Renderer.Error.unsupported) { try WebGPU.element(index, of: [7, 8]) } }
        }

        @Test
        func `A product that does not fit is refused`() throws {
            #expect(try WebGPU.product(3, 4) == 12)
            #expect(try WebGPU.product(.max, 1) == .max)
            #expect(throws: Picture.Renderer.Error.unsupported) { try WebGPU.product(.max / 2 + 1, 2) }
        }

        @Test
        func `A place after another is refused where 32 bits do not hold it`() throws {
            #expect(try WebGPU.Context.place(3, after: 4) == 7)
            #expect(try WebGPU.Context.place(1, after: .max - 1) == .max)
            #expect(throws: Picture.Renderer.Error.unsupported) { try WebGPU.Context.place(1, after: .max) }
            #expect(throws: Picture.Renderer.Error.unsupported) { try WebGPU.Context.place(-1, after: 4) }
        }

        @Test
        func `Words are taken in sixteen steps between two powers of two, up to the largest number`() {
            func before(_ words: Int) -> Int {
                let words = Swift.max(words, 1)
                guard words > 64 else { return 64 }
                let step = 1 << Swift.max(Int.bitWidth - (words - 1).leadingZeroBitCount - 4, 0)
                return (words + step - 1) / step * step
            }
            var generator = Mixer(state: 7)
            let random = (0..<200).map { _ in Int(truncatingIfNeeded: generator.next() >> UInt64.random(in: 2...60, using: &generator)) }
            for words in [-1, 0, 1, 64, 65, 72, 73, 128, 129, 1000, 1 << 40] + random { #expect(WebGPU.Context.size(words) == before(words), "\(words)") }
            #expect(WebGPU.Context.size(65) == 72)
            #expect(WebGPU.Context.size(.max) == .max)
            #expect(WebGPU.Context.size(.max - 1) == .max - 1)
        }

        @Test
        func `A spot is moved to the page its number stands for, and a spot without a page stays`() throws {
            let box = Picture.Renderer.CPU.Box(left: 0, top: 0, right: 1, bottom: 1)
            let spot = WebGPU.Atlas.Spot(page: 1, left: 2, top: 3, area: box, evenOdd: true)
            #expect(try spot.on([5, 9]).page == 9)
            #expect(try WebGPU.Atlas.Spot(page: nil, left: 0, top: 0, area: box, evenOdd: false).on([]).page == nil)
            #expect(throws: Picture.Renderer.Error.unsupported) { try spot.on([5]) }
        }

        @Test
        func `Shapes go on a shelf beside each other, then on a new shelf, then on a new page`() {
            func covered(_ width: Int, _ height: Int) -> WebGPU.Covered {
                let box = Picture.Renderer.CPU.Box(left: 0, top: 0, right: width, bottom: height)
                return .init(paint: .solid(.white), area: box, coverage: .computed([Float](repeating: 1, count: width * height)))
            }
            let atlas = WebGPU.Atlas([covered(2, 1), covered(4, 3), covered(2, 3), covered(3, 2), covered(6, 5)], columns: 6, rows: 5)
            let places = atlas.spots.map { [$0?.page, $0?.left, $0?.top] }
            #expect(places == [[1, 3, 3], [1, 0, 0], [1, 4, 0], [1, 0, 3], [0, 0, 0]])
            #expect(atlas.pages.map(\.patches.count) == [1, 4])
            #expect(atlas.pages.map(\.starts) == [[0], [0, 12, 18, 24]])
        }
    }

    struct Mixer: RandomNumberGenerator {
        var state: UInt64

        mutating func next() -> UInt64 {
            state &+= 0x9E37_79B9_7F4A_7C15
            var value = state
            value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
            value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
            return value ^ (value >> 31)
        }
    }
#endif
