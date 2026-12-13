#if Metal && canImport(Metal)
    import Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Drawing {
        enum Part {
            case layer(Picture.Layer, Fold?, Picture.Renderer.CPU.State)
            case image(Picture.Shape, Picture.Renderer.CPU.State)
        }
    }
#endif
