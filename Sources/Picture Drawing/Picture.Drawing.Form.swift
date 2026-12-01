#if Drawing
    public import Picture

    extension Picture.Drawing {
        /// The form a frame's pixels are asked for in: working pixels, as a still or a later drawing takes them,
        /// or pixels encoded as `Pixel.BGRA(_:)` encodes each, as a movie takes them, which an answer
        /// on the GPU encodes itself and reads back at a quarter of the bytes.
        public enum Form: Sendable, Hashable {
            case working
            case encoded
        }
    }
#endif
