import Picture
import Testing

extension `Picture Tests` {
    @Suite
    struct `An encoded pixel is a working pixel in eight bits` {}
}

extension `Picture Tests`.`An encoded pixel is a working pixel in eight bits` {
    @Test func `an opaque encoded pixel is its levels' linear light, within a millionth of its colour's; any other is its colour's`() throws {
        try (UInt8.min...UInt8.max).forEach { level in
            let opaque = try #require(Pixel::Pixel.BGRA(blue: level, green: 255 - level, red: level / 2, alpha: 255))
            let working = Picture.Pixel(opaque)
            let colour = Picture.Color(opaque).pixel
            #expect(working.color.blue == Pixel::Pixel.BGRA.linear(level) && working.alpha == 1)
            #expect(abs(working.color.blue - colour.color.blue) <= colour.color.blue * 1e-6)
            #expect(abs(working.color.green - colour.color.green) <= colour.color.green * 1e-6)
            #expect(abs(working.color.red - colour.color.red) <= colour.color.red * 1e-6)
            let cover = Swift.min(Swift.max(level, 1), 254)
            let under = try #require(Pixel::Pixel.BGRA(blue: cover / 3, green: cover, red: 0, alpha: cover))
            #expect(Picture.Pixel(under) == Picture.Color(under).pixel)
        }
    }

    @Test func `an opaque encoded pixel becomes a working pixel and comes back as itself`() throws {
        try (UInt8.min...UInt8.max).forEach { level in
            let pixel = try #require(Pixel::Pixel.BGRA(blue: level, green: level, red: level, alpha: 255))
            #expect(Pixel::Pixel.BGRA(Picture.Pixel(pixel)) == pixel)
        }
    }
}
