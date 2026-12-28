import Byte
import IETF_RFC_9923
import Picture_Test_Support
import Testing

@testable import Picture_Coder

#if Coder
    @Suite struct `Digest Tests` {
        @Test func `A picture's digest is FNV-1a of its canonical bytes`() throws {
            let square = Picture.Plane.Path(Picture.Plane.Rectangle(llx: 0, lly: 0, urx: 10, ury: 10))
            let white: Picture = [.fill(square, .solid(.white))]
            let black: Picture = [.fill(square, .solid(.black))]
            let pictures: [Picture] = [.empty, white, black]
            for picture in pictures {
                let bytes: [UInt8] = try picture.bytes().map { UInt8($0) }
                #expect(picture.digest == IETF.RFC.`9923`.`FNV-1a`<UInt64>.hash(bytes))
            }
            #expect(white.digest != black.digest)
        }
    }
#endif
