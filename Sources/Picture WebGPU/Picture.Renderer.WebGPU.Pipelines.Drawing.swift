#if WebGPU
    import Picture
    import Shader
    import Shader_WebGPU

    extension Picture.Renderer.WebGPU.Pipelines {
        /// What makes a stage: its two entries by their names, the format of what it draws into, nil for the
        /// page's canvas, and how a drawn colour meets the one already there.
        struct Drawing: Hashable {
            var vertex: Swift.String
            var fragment: Swift.String
            var format: Shader.WebGPU.Texture.Format? = .rgba16float
            var blend: Shader.WebGPU.Blend = .replace
        }
    }
#endif
