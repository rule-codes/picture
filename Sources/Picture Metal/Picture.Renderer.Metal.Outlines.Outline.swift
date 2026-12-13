#if Metal && canImport(Metal)
    import Cache
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Outlines {
        enum Outline: Sendable {
            case rings(Rings)
            case left
            case edges(Picture.Renderer.CPU.Box, Picture.Renderer.Edges)
            case bare
        }
    }
#endif
