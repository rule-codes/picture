import Picture_Coder
import Picture_Test_Support
import Testing

#if Coder
    @Suite struct `Picture.Laws Tests` {
        static let square = Picture.Plane.Path(Picture.Plane.Rectangle(llx: 0, lly: 0, urx: 8, ury: 8))

        @Test func `A colour and a picture read back as they were written`() throws {
            let picture: Picture = [.fill(Self.square, .solid(.white))]
            #expect(try Picture.Laws.writes(Picture.Color.white))
            #expect(try Picture.Laws.writes(picture))
        }

        @Test func `A picture holding a part of a picture reads back as it was written`() throws {
            let part = Picture.Image.Part(
                [.fill(Self.square, .solid(.black))],
                in: .init(llx: 0, lly: 0, urx: 8, ury: 8),
                scale: 2
            )
            #expect(try Picture.Laws.reads(part, in: Self.square))
        }
    }
#endif
