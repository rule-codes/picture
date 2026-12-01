#if Drawing
    public import Picture

    extension Picture.Drawing {
        /// A kind of part of a picture that an answer leaves to the renderer in pure Swift: an element, or an
        /// effect over a layer.
        public enum Fallback: Sendable, Hashable {
            case sprites
            case scene
            case pane
            case image
            case zoom
            case chromatic
            case pixelation
            case kaleidoscope
            case swirl
            case outline
        }
    }
#endif
