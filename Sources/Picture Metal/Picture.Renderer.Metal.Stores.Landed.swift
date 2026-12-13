#if Metal && canImport(Metal)
    import Metal
    import Picture
    import Picture_CPU

    extension Picture.Renderer.Metal.Stores {
        enum Landed: Sendable {
            case stored(Picture.Renderer.CPU.Box, [SIMD4<Float16>])
            case render(Raster<Picture.Pixel>)
            case encode(Raster<Pixel::Pixel.BGRA>)
        }
    }
#endif
