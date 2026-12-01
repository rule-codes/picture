import Raster

extension Picture.Image {
    /// An image's raster and the hash of its pixels, made once, when the raster is given, and carried by every
    /// copy of the image.
    struct Held: Sendable {
        let raster: Raster<Picture.Pixel>
        let hash: Int

        init(_ raster: Raster<Picture.Pixel>) {
            var hasher = Hasher()
            hasher.combine(raster)
            self.init(raster, hash: hasher.finalize())
        }

        init(_ raster: Raster<Picture.Pixel>, hash: Int) {
            self.raster = raster
            self.hash = hash
        }
    }
}
