#if WebGPU
    import Picture
    import Shader
    import Shader_WebGPU

    extension Picture.Renderer.WebGPU {
        struct Waiting {
            var clear: SIMD4<Float>?
            var draws: [Draw] = []
            var reads: Set<Shader.WebGPU.Texture> = []
            var after: [Shader.WebGPU.Texture] = []

            init(clear: SIMD4<Float>? = nil) {
                self.clear = clear
            }
        }
    }
#endif
