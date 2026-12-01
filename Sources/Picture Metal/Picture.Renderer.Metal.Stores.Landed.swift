#if Metal && canImport(Metal)
    import Metal
    import Picture
    import Picture_CPU

    extension Picture.Renderer.Metal.Stores {
        /// What a set of commands that drew a picture into a raster left once it finished.
        enum Landed: Sendable {
            /// A picture's pixels over a box as the GPU holds them, still to be made working pixels.
            case stored(Picture.Renderer.CPU.Box, [SIMD4<Float16>])
            case render(Raster<Picture.Pixel>)
            case encode(Raster<Pixel::Pixel.BGRA>)
        }
    }
#endif
