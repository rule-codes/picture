#if Coder
    public import Picture

    extension Picture.Shape.Fill: Picture.Coder.Coded {
        public func write(into writer: inout Picture.Coder.Writer) throws(Picture.Coder.Error) {
            try writer.write(paint)
            writer.rule(rule)
        }

        public init(from reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) {
            let paint = try reader.read(Picture.Paint.self)
            self.init(paint, rule: try reader.rule())
        }
    }
#endif
