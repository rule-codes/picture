#if Coder
    public import Picture

    extension Picture.Gradient.Stop: Picture.Coder.Coded {
        public func write(into writer: inout Picture.Coder.Writer) throws(Picture.Coder.Error) {
            writer.float(offset)
            writer.color(color)
        }

        public init(from reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) {
            let offset = try reader.float()
            self.init(offset: offset, color: try reader.color())
        }
    }
#endif
