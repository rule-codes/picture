#if Coder
    public import Picture

    extension Picture.Shape: Picture.Coder.Coded {
        public func write(into writer: inout Picture.Coder.Writer) throws(Picture.Coder.Error) {
            writer.path(path)
            try writer.write(fill)
            try writer.write(stroke)
        }

        public init(from reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) {
            let path = try reader.path()
            let fill = try reader.optional(Fill.self)
            self.init(path, fill: fill, stroke: try reader.optional(Stroke.self))
        }
    }
#endif
