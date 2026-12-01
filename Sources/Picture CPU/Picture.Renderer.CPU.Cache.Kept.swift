#if CPU
    import Cache
    package import Picture

    extension Picture.Renderer.CPU.Cache {
        /// A kept raster, and its hash.
        struct Kept: Sendable {
            let raster: Raster<Picture.Pixel>
            let hash: Int
        }
    }
#endif
