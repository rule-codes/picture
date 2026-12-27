#if CPU
    import Picture
    import Picture_CPU
    import Testing

    @Suite
    struct `Picture.Renderer.CPU.Box Tests` {
        typealias Box = Picture.Renderer.CPU.Box

        static let reach = Int(Box.reach)
        static let whole = Box(left: -reach, top: -reach, right: reach, bottom: reach)

        @Test
        func `An edge beyond the reach stands at the reach`() {
            #expect(Box(left: .min, top: .min, right: .max, bottom: .max) == Self.whole)
            #expect(Box(x: -.infinity, .infinity, y: -1e300, 1e300) == Self.whole)
            #expect(Box(left: -Self.reach, top: 1 - Self.reach, right: Self.reach - 1, bottom: Self.reach).corners == [-Box.reach, 1 - Box.reach, Box.reach - 1, Box.reach])
            #expect(Self.whole.expanded(.max, .max) == Self.whole)
            #expect(Box(left: 0, top: 0, right: 1, bottom: 1).moved(.min, .max) == Box(left: -Self.reach, top: Self.reach, right: 1 - Self.reach, bottom: Self.reach))
        }

        @Test
        func `The widest box has a width and an area`() {
            #expect(Self.whole.width == 2 * Self.reach)
            #expect(Self.whole.height == 2 * Self.reach)
            #expect(Self.whole.area == 4 * Self.reach * Self.reach)
        }

        @Test
        func `A box around lengths holds each pixel they touch, and one of no number is empty`() {
            #expect(Box(x: 0.2, 3.1, y: -1.5, 2) == Box(left: 0, top: -2, right: 4, bottom: 2))
            #expect(Box(x: 3.5, 3.5, y: 0, 2) == Box(left: 3, top: 0, right: 4, bottom: 2))
            #expect(Box(x: .nan, 3, y: 0, 2) == .empty)
            #expect(Box(x: 3, 2, y: 0, 2) == .empty)
            #expect(Box(.init(llx: 0, lly: 0, urx: 2, ury: 2), .init(rows: [[1, 0, .nan], [0, 1, 0]])) == .empty)
            #expect(Box.empty.expanded(1, 1) == .empty)
        }

        @Test
        func `The pixels are numbered row by row, up to the last pixel of the widest box`() {
            let box = Box(left: -2, top: 3, right: 5, bottom: 9)
            #expect(box.index(-2, 3) == 0)
            #expect(box.index(4, 3) == 6)
            #expect(box.index(-2, 4) == 7)
            #expect(box.index(4, 8) == box.area - 1)
            #expect(Self.whole.index(Self.reach - 1, Self.reach - 1) == Self.whole.area - 1)
        }

        @Test(arguments: [(0.0, 0), (-3, 0), (.nan, 0), (0.1, 1), (4, 4), (4.5, 5), (.infinity, Int(Picture.Renderer.CPU.Box.reach)), (1e300, Int(Picture.Renderer.CPU.Box.reach))])
        func `A length takes the whole pixels that hold it, none without a length and at most the reach`(length: Double, pixels: Int) {
            #expect(Box.pixels(length) == pixels)
        }

        @Test
        func `A mask gives its value inside its box and nothing beside it or where it holds none`() {
            let mask = Picture.Renderer.CPU.Mask(box: Box(left: 1, top: 1, right: 3, bottom: 3), values: [0.25, 0.5, 0.75])
            #expect([mask[1, 1], mask[2, 1], mask[1, 2]] == [0.25, 0.5, 0.75])
            #expect([mask[2, 2], mask[0, 1], mask[3, 1], mask[1, 0], mask[1, 3]] == [0, 0, 0, 0, 0])
        }
    }
#endif
