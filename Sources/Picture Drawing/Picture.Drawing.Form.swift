#if Drawing
    public import Picture

    extension Picture.Drawing {
        public enum Form: Sendable, Hashable {
            case working
            case encoded
        }
    }
#endif
