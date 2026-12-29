#if CPU && Drawing
    public import Picture
    public import Picture_Drawing

    extension Picture.Drawing {
        public static var cpu: Self {
            cpu(keeping: Cardinal(Picture.Renderer.CPU.keeping.magnitude))
        }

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
