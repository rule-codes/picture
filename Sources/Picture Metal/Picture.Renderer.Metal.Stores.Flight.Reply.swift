#if Metal && canImport(Metal)
    import Metal
    import Picture
    import Picture_CPU

    extension Picture.Renderer.Metal.Stores.Flight {
        /// A picture drawn into a raster by a set of commands: the canvas its pixels are read from once they
        /// finish, as working pixels, or as pixels the GPU encoded, over a ground of some size.
        enum Reply {
            case render(Picture.Renderer.Metal.Canvas)
            case encode(Picture.Renderer.Metal.Canvas, Picture.Renderer.Metal.Drawing.Encoded, width: Cardinal, height: Cardinal)
        }
    }
#endif
