#if Metal && canImport(Metal)
    import Metal
    import Shader
    import Shader_Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Drawing {
        /// What one paint of a shape puts down: the paint, the area of the canvas it reaches and how its path
        /// covers each pixel there.
        struct Covered: Sendable {
            let paint: Picture.Paint
            let area: Picture.Renderer.CPU.Box
            let coverage: Coverage
        }
    }
#endif
