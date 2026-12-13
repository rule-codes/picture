#if Metal && canImport(Metal)
    import Metal
    import Shader
    import Shader_Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Drawing {
        enum Coverage: Sendable {
            case computed([Float])
            case edges(Picture.Renderer.Edges)
        }
    }
#endif
