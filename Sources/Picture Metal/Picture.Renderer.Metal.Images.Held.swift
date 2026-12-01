#if Metal && canImport(Metal)
    import Cache
    import Metal
    import Shader
    import Shader_Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Images {
        /// A part's sheet, in memory only the GPU writes, and only with the commands that draw it; how many
        /// sets of commands not yet finished write or read it; and whether the store has let go of it. Let go
        /// of and used by none, its memory goes back to the pool.
        struct Held {
            let sheet: Picture.Renderer.Metal.Canvas
            var uses = 1
            var released = false
        }
    }
#endif
