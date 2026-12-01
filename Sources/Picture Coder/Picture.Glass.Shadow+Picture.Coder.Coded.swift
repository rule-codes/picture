#if Coder
    public import Picture

    extension Picture.Glass.Shadow: Picture.Coder.Coded {
        public func write(into writer: inout Picture.Coder.Writer) throws(Picture.Coder.Error) {
            writer.color(color)
            writer.double(softness)
            writer.vector(offset)
        }

        public init(from reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) {
            let color = try reader.color()
            let softness = try reader.double()
            self.init(color: color, softness: softness, offset: try reader.vector())
        }
    }
#endif
