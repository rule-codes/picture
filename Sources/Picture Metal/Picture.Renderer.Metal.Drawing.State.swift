#if Metal && canImport(Metal)
    import Metal
    import Shader
    import Shader_Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Drawing {
        /// Where an element draws: the CPU renderer's state, and its mask where the GPU reads it.
        struct State {
            var cpu: Picture.Renderer.CPU.State
            var mask: Mask?
        }
    }
#endif
