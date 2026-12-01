#if Metal && canImport(Metal)
    import Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Drawing {
        /// One thing a resolve puts down: a layer with what its composite takes over, or a shape filled with an
        /// image's part, each under the state of the groups it lies in.
        enum Part {
            case layer(Picture.Layer, Fold?, Picture.Renderer.CPU.State)
            case image(Picture.Shape, Picture.Renderer.CPU.State)
        }
    }
#endif
