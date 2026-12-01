import Byte
import Picture_Test_Support
import Testing

@testable import Picture_Coder

#if Coder
    @Suite struct `Digest Tests` {
        /// FNV-1a in 64 bits, written out here so the digest is held to the algorithm and not to itself.
        static func fnv(_ bytes: [UInt8]) -> UInt64 {
            var hash: UInt64 = 0xcbf2_9ce4_8422_2325
            for byte in bytes {
                hash = (hash ^ UInt64(byte)) &* 0x100_0000_01b3
            }
            return hash
        }

        @Test func `FNV-1a as written here gives the published values`() {
            #expect(Self.fnv([]) == 0xcbf2_9ce4_8422_2325)
            #expect(Self.fnv([0x61]) == 0xaf63_dc4c_8601_ec8c)
        }

        @Test func `A picture's digest is FNV-1a of its canonical bytes`() throws {
            let square = Picture.Plane.Path(Picture.Plane.Rectangle(llx: 0, lly: 0, urx: 10, ury: 10))
            let white: Picture = [.fill(square, .solid(.white))]
            let black: Picture = [.fill(square, .solid(.black))]
            let pictures: [Picture] = [.empty, white, black]
            for picture in pictures {
                let bytes: [UInt8] = try picture.bytes().map { UInt8($0) }
                #expect(picture.digest == Self.fnv(bytes))
            }
            #expect(white.digest != black.digest)
        }
    }
#endif
