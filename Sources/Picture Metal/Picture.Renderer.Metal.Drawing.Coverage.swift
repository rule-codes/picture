#if Metal && canImport(Metal)
    import Metal
    import Shader
    import Shader_Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Drawing {
        /// The share of each pixel of an area a path covers: worked out on the CPU, or left to the GPU as edges.
        enum Coverage: Sendable {
            case computed([Float])
            case edges(Picture.Renderer.Edges)
        }
    }
#endif
