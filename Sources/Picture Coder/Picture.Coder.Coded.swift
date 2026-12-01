#if Coder
    public import Picture

    extension Picture.Coder {
        /// A part of a picture in the picture's canonical byte form: it writes its stored values in a fixed order
        /// and reads them back in the same order, so that what it reads writes the same bytes again.
        public protocol Coded: Sendable {
            func write(into writer: inout Picture.Coder.Writer) throws(Picture.Coder.Error)

            init(from reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error)
        }
    }

    extension Picture.Coder.Coded {
        /// This part's coder, reading back the drawings `Picture.Coder.Reader` knows of itself.
        public static var coder: Picture.Coder.Part<Self> { Picture.Coder.Part() }
    }
#endif
