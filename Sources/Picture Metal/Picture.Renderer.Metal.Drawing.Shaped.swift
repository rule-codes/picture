#if Metal && canImport(Metal)
    import Metal
    import Shader
    import Shader_Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Drawing {
        /// What one shape's coverage is worked out from, handed whole to the task that works it out.
        struct Shaped: Sendable {
            let place: Int
            let shape: Picture.Shape
            let keys: Picture.Renderer.Metal.Outlines.Keys
            let found: Picture.Renderer.Metal.Outlines.Found
        }
    }
#endif
