#if Metal && canImport(Metal)
    public import Picture
    public import Shader
    public import Shader_Metal

    extension Picture.Renderer.Error.Device {
        public init(_ failure: Shader.Metal.Failure) {
            self.init(failure.call, reason: failure.reason)
        }
    }
#endif
