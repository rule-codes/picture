import Raster

extension Picture.Image {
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
