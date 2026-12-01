#if Drawing
    public import Picture

    extension Picture.Drawing {
        /// What drawing a picture gives: its pixels in the form asked for, and each part the answer could not draw its own way
        /// and left to the renderer in pure Swift, in the order it met them.
        public struct Frame: Sendable, Equatable {
            public var pixels: Pixels
            public var left: [Fallback]

            public init(pixels: Pixels, left: [Fallback] = []) {
                self.pixels = pixels
                self.left = left
            }
        }
    }
#endif
