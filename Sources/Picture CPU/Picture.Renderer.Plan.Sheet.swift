#if CPU
    package import Picture

    extension Picture.Renderer.Plan {
        /// One sheet of working pixels: the canvas itself, a layer's content, or what a step of a layer's effects
        /// makes of the sheet before it.
        package struct Sheet: Hashable, Sendable {
            /// The pixels it covers.
            package var box: Picture.Renderer.CPU.Box

            /// The sheet its layer goes onto; nil for the canvas itself.
            package var beneath: Int?
        }
    }
#endif
