#if Metal && canImport(Metal)
    import Metal
    import Picture
    import Shader
    import Shader_Metal

    extension Picture.Renderer.Metal {
        /// What a context draws with and never changes: the GPU, the queues its kept parts are drawn on, and the
        /// timing each kernel is counted in, where the kernels are being timed.
        struct Setup: Sendable {
            let gpu: Device
            let lanes: [any MTLCommandQueue]
            let timing: Shader.Metal.Timing?
        }
    }
#endif
