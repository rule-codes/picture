#if Metal && canImport(Metal)
    import Metal
    import Shader
    import Shader_Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Drawing {
        /// A clip's mask in memory the GPU reads.
        struct Mask {
            let box: Picture.Renderer.CPU.Box
            let buffer: any MTLBuffer
        }
    }
#endif
