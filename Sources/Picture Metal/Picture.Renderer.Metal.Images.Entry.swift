#if Metal && canImport(Metal)
    import Cache
    import Metal
    import Shader
    import Shader_Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Images {
        /// A part in the store: the sheet it is held as, and the end of the commands that draw it.
        struct Entry {
            let held: Int
            let finish: Picture.Renderer.Metal.Finish
        }
    }
#endif
