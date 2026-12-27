public import Pixel
public import Raster

extension Raster where Pixel == Picture.Pixel {
    public init(_ raster: Raster<Pixel::Pixel.BGRA>) {
        self = raster.map { pixel in Picture.Pixel(pixel) }
    }

    public init(width: Cardinal, height: Cardinal, over background: Picture.Pixel) throws(Picture.Renderer.Error) {
        do throws(Raster<Picture.Pixel>.Error) {
            try self.init(width: width, height: height, repeating: background)
        } catch {
            throw .unsupported
        }
    }
}
