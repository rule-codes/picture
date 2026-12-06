#if WebGPU
    import Picture
    import Shader
    import Shader_WebGPU

    extension Picture.Renderer.WebGPU {
        /// The draws that wait for a canvas's one pass, in their order.
        struct Waiting {
            /// What the pass clears the canvas's texture to as it begins; nil where it keeps what the texture holds.
            var clear: SIMD4<Float>?
            var draws: [Draw] = []
            /// The textures the draws read.
            var reads: Set<Shader.WebGPU.Texture> = []
            /// The textures given up while a draw here still reads them: given back after the pass.
            var after: [Shader.WebGPU.Texture] = []

            init(clear: SIMD4<Float>? = nil) {
                self.clear = clear
            }
        }
    }
#endif
