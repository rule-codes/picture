#if Coder
    public import Picture

    extension Picture.Coder {
        public protocol Coded: Sendable {
            func write(into writer: inout Picture.Coder.Writer) throws(Picture.Coder.Error)

            init(from reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error)
        }
    }

    extension Picture.Coder.Coded {
        public static var coder: Picture.Coder.Part<Self> { Picture.Coder.Part() }
    }
#endif
