#if Coder
    public import Picture

    extension Picture.Coder {
        public protocol Drawing: Picture.Image.Drawing, Coded {
            static var kind: Swift.String { get }
        }
    }
#endif
