#if Coder
    public import Picture

    extension Picture.Color: Picture.Coder.Coded {
        public func write(into writer: inout Picture.Coder.Writer) throws(Picture.Coder.Error) {
            writer.color(self)
        }

        public init(from reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) {
            self = try reader.color()
        }
    }
#endif
