#if Drawing
    public import Picture

    extension Picture.Drawing {
        public struct Frame: Sendable, Hashable {
            public var pixels: Pixels
            public var left: [Fallback]

            public init(pixels: Pixels, left: [Fallback] = []) {
                self.pixels = pixels
                self.left = left
            }
        }
    }
#endif
