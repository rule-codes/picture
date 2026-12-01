#if Coder
    public import Picture

    extension Picture.Gradient: Picture.Coder.Coded {
        public func write(into writer: inout Picture.Coder.Writer) throws(Picture.Coder.Error) {
            try writer.write(stops)
        }

        public init(from reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) {
            self.init(try reader.array(Stop.self))
        }
    }
#endif
