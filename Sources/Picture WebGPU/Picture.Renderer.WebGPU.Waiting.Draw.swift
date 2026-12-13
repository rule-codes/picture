#if WebGPU
    import Picture
    import Shader
    import Shader_WebGPU

    extension Picture.Renderer.WebGPU.Waiting {
        struct Draw {
            let stage: Shader.WebGPU.Stage
            let vertices: Int
            let bases: [UInt32]
            let textures: [Shader.WebGPU.Texture?]
            let within: SIMD4<Int32>?
        }
    }
#endif
