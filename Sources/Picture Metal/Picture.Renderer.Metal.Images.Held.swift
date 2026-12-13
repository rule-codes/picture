#if Metal && canImport(Metal)
    import Cache
    import Metal
    import Shader
    import Shader_Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Images {
        struct Held {
            let sheet: Picture.Renderer.Metal.Canvas
            var uses = 1
            var released = false
        }
    }
#endif
