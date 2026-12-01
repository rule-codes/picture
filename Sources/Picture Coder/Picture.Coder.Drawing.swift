#if Coder
    public import Picture

    extension Picture.Coder {
        /// A drawing an image is drawn from, with a canonical byte form: written after its kind, a name no other
        /// kind of drawing has, and read back by a coder given its type. The name is part of the form, so it never
        /// changes once bytes are kept under it.
        public protocol Drawing: Picture.Image.Drawing, Coded {
            static var kind: Swift.String { get }
        }
    }
#endif
