public import Raster

extension Picture.Image {
    public enum Content: Sendable, Hashable {
        case pixels(Raster<Picture.Pixel>)

        case drawing(Source)
    }
}
