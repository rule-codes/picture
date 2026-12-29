import ISO_14496_22_Test_Support
import Picture
import Picture_Test_Support
import Testing

extension `Picture Tests` {
    @Suite
    struct `An ink sets text in its font at its size and tracking` {}
}

extension `Picture Tests`.`An ink sets text in its font at its size and tracking` {
    static let font = ISO.`14496`.`22`.FontFile(
        sketches: [.init(advance: 500, contours: [[(0, 0), (400, 0), (400, 700), (0, 700)]]), .init(advance: 600), .init(advance: 300)],
        mapping: [0x41: 0, 0x31: 1, 0x32: 2]
    )

    @Test
    func `A text is Typesetting's of the ink's font, size and tracking`() throws {
        let ink = Picture.Ink(font: Self.font, size: 20, color: .white, tracking: 0.5)
        #expect(try ink.text("AB") == (try Typesetting.Text("AB", font: Self.font, size: 20, tracking: 0.5)))
        #expect(try ink.text("AB", size: 30) == (try Typesetting.Text("AB", font: Self.font, size: 30, tracking: 0.5)))
        #expect(
            try ink.text("12", figures: .tabular) == (try Typesetting.Text("12", font: Self.font, size: 20, tracking: 0.5, figures: .tabular))
        )
    }

    @Test
    func `Tracking is 0 by default`() {
        #expect(Picture.Ink(font: Self.font, size: 20, color: .white).tracking == 0)
    }

    @Test
    func `A cell of type that is not fixed pitch is as wide as a capital M set in the ink`() throws {
        let ink = Picture.Ink(font: Self.font, size: 20, color: .white, tracking: 0.5)
        #expect(try ink.cell == (try ink.text("M").glyphs.first?.advance))
    }

    @Test
    func `An ink written short is white and untracked unless a colour is given`() throws {
        let white = Picture.Ink(Self.font, 20)
        #expect(white.size == 20 && white.color == .white && white.tracking == 0)
        #expect(try white.text("AB") == (try Typesetting.Text("AB", font: Self.font, size: 20)))
        let red = Picture.Ink(Self.font, 14, Picture.Color(hex: 0xFF0000))
        #expect(red.size == 14 && red.color == Picture.Color(hex: 0xFF0000) && red.tracking == 0)
    }

    @Test
    func `A cell of fixed-pitch type is as wide as its space`() throws {
        let font = ISO.`14496`.`22`.FontFile(
            sketches: [.init(advance: 500), .init(advance: 600)],
            mapping: [0x4D: 0, 0x20: 1],
            os2: .init(version: 4, panose: [2, 0, 0, 9, 0, 0, 0, 0, 0, 0])
        )
        #expect(try Picture.Ink(font: font, size: 20, color: .white).cell == 12)
    }
}
