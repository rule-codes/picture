public import Pixel
public import Raster

extension Raster where Pixel == Picture.Pixel {
    /// An encoded raster as working pixels, each pixel as `Picture.Pixel.init(_:)` of a `Pixel.BGRA` makes
    /// it: sRGB 8-bit premultiplied into linear light, premultiplied. It is the inverse of turning working
    /// pixels into encoded ones: `map { Pixel.BGRA($0) }` of the result is the raster it was made from, pixel
    /// for pixel.
    public init(_ raster: Raster<Pixel::Pixel.BGRA>) {
        self = raster.map { pixel in Picture.Pixel(pixel) }
    }
}
