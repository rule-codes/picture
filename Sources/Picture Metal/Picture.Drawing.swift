#if Metal && canImport(Metal)
    public import Picture
    public import Picture_Drawing
    public import Shader
    public import Shader_Metal

    extension Picture.Drawing {
        /// Drawing answered on the GPU through Metal, or nil where the machine has none: one owner of the GPU's
        /// memory, `Picture.Renderer.Metal.Owner`, behind every copy of this value, which keeps buffers, outlines,
        /// sheets and images from one picture to the next. `pixels` as for
        /// `Picture.Renderer.Metal.Context.init(keeping:timing:)`.
        public static func metal(keeping pixels: Cardinal? = nil, timing: Shader.Metal.Timing? = nil) -> Self? {
            guard let owner = Picture.Renderer.Metal.Owner(keeping: pixels, timing: timing) else { return nil }
            return Self(
                make: { input async throws(Typesetting.Error) in try await owner.make(input.making) },
                draw: { input async throws(Picture.Renderer.Error) in
                    try await owner.frame(input.picture, width: input.width, height: input.height, over: input.background, as: input.form)
                }
            )
        }
    }
#endif
