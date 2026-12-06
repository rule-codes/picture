#if WebGPU
    import Picture
    import Shader
    import Shader_WebGPU

    extension Picture.Renderer.WebGPU.Waiting {
        /// One draw of a stage, with the places of its arguments, the textures it reads and the part of the
        /// canvas it is limited to.
        struct Draw {
            let stage: Shader.WebGPU.Stage
            let vertices: Int
            let bases: [UInt32]
            let textures: [Shader.WebGPU.Texture?]
            let within: SIMD4<Int32>?
        }
    }
#endif
