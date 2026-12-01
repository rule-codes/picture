#if Coder
    public import Picture

    extension Picture: Picture.Coder.Coded {
        public func write(into writer: inout Picture.Coder.Writer) throws(Picture.Coder.Error) {
            try writer.write(elements)
        }

        public init(from reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) {
            self.init(try reader.array(Element.self))
        }
    }
#endif
