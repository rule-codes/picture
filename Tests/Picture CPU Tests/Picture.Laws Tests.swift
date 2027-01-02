import Picture_CPU
import Picture_Drawing
import Picture_Test_Support
import Standard_Library_Extensions_Test_Support
import Testing

#if CPU && Drawing
    @Suite(.hang) struct `Picture.Laws Tests` {
        static let square = Picture.Plane.Path(Picture.Plane.Rectangle(llx: 1, lly: 1, urx: 6, ury: 5))
        static let picture: Picture = [.fill(square, .solid(.white))]

        @Test func `A part of a picture draws the same each time`() throws {
            let part = Picture.Image.Part(Self.picture, in: .init(llx: 0, lly: 0, urx: 8, ury: 8), scale: 2)
            #expect(try Picture.Laws.draws(part, through: .cpu))
        }

        @Test func `The CPU renderer encodes what it renders`() throws {
            let raster = try Raster<Picture.Pixel>(width: 8, height: 6, over: .transparent)
            #expect(try Picture.Laws.encodes(.cpu, Self.picture, over: raster))
        }

        @Test func `The CPU drawing's encoded frame is its working frame, encoded`() async throws {
            #expect(try await Picture.Laws.frames(.cpu, Self.picture, width: 8, height: 6, over: .transparent))
            #expect(try await Picture.Laws.frames(.init(.cpu), Self.picture, width: 8, height: 6, over: .transparent))
        }
    }
#endif
