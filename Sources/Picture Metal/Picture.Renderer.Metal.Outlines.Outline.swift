#if Metal && canImport(Metal)
    import Cache
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Outlines {
        /// What is kept under a key: a shape's outline, as rings or a stroke left to the CPU; or its edges, binned
        /// over the area of raster space they cover, or nothing where that area is empty.
        enum Outline: Sendable {
            case rings(Rings)
            case left
            case edges(Picture.Renderer.CPU.Box, Picture.Renderer.Edges)
            case bare
        }
    }
#endif
