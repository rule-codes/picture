#if CPU && Drawing
    public import Picture
    public import Picture_Drawing

    extension Picture.Drawing {
        /// Drawing answered by the renderer in pure Swift, keeping up to 2²⁵ pixels of what it draws for images
        /// that name their picture, from one picture to the next.
        public static var cpu: Self {
            cpu(keeping: Cardinal(UInt(Picture.Renderer.CPU.keeping)))
        }

        /// Drawing answered by the renderer in pure Swift, keeping at most `pixels` pixels of what it draws for
        /// images that name their picture, from one picture to the next, behind every copy of this value.
        public static func cpu(keeping pixels: Cardinal) -> Self {
            let making = Picture.Drawing.Owner()
            let owner = Picture.Renderer.CPU.Owner(bound: Int(clamping: pixels))
            return Self(
                make: { input async throws(Typesetting.Error) in try await making.make(input.making) },
                draw: { input async throws(Picture.Renderer.Error) in
                    try await owner.frame(input.picture, width: input.width, height: input.height, over: input.background, as: input.form)
                }
            )
        }
    }
#endif
