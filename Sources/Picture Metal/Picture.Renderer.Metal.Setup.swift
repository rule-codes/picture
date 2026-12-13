#if Metal && canImport(Metal)
    import Metal
    import Picture
    import Shader
    import Shader_Metal

    extension Picture.Renderer.Metal {
        struct Setup: Sendable {
            let gpu: Device
            let lanes: [any MTLCommandQueue]
            let timing: Shader.Metal.Timing?
        }
    }
#endif
