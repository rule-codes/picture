#if Drawing
    public import Picture

    extension Picture.Drawing {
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
