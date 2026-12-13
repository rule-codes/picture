#if WebGPU
    import Picture
    import Shader
    import Shader_WebGPU

    extension Picture.Renderer.WebGPU.Pipelines {
        struct Drawing: Hashable {
            var vertex: Swift.String
            var fragment: Swift.String
            var format: Shader.WebGPU.Texture.Format? = .rgba16float
            var blend: Shader.WebGPU.Blend = .replace
        }
    }
#endif
