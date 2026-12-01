#if Coder
    public import Picture

    extension Picture.Paint.Linear: Picture.Coder.Coded {
        public func write(into writer: inout Picture.Coder.Writer) throws(Picture.Coder.Error) {
            writer.point(start)
            writer.point(end)
            try writer.write(gradient)
        }

        public init(from reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) {
            let start = try reader.point()
            let end = try reader.point()
            self.init(from: start, to: end, try reader.read(Picture.Gradient.self))
        }
    }
#endif
