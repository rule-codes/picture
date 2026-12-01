#if Coder
    public import Picture

    extension Picture.Shape.Stroke: Picture.Coder.Coded {
        public func write(into writer: inout Picture.Coder.Writer) throws(Picture.Coder.Error) {
            try writer.write(paint)
            writer.pen(pen)
        }

        public init(from reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) {
            let paint = try reader.read(Picture.Paint.self)
            self.init(paint, pen: try reader.pen())
        }
    }
#endif
