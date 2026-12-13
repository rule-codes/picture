public import Pixel
public import Raster

extension Raster where Pixel == Picture.Pixel {
    public init(_ raster: Raster<Pixel::Pixel.BGRA>) {
        self = raster.map { pixel in Picture.Pixel(pixel) }
    }
}
