#if Coder
    public import Picture

    extension Picture.Image.Part: Picture.Coder.Drawing {
        public static var kind: Swift.String { "Picture.Image.Part" }

        public func write(into writer: inout Picture.Coder.Writer) throws(Picture.Coder.Error) {
            try writer.write(picture)
            writer.rectangle(rectangle)
            writer.double(scale)
            writer.cardinal(samples)
        }

        public init(from reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) {
            let picture = try reader.read(Picture.self)
            let rectangle = try reader.rectangle()
            let scale = try reader.double()
            self.init(picture, in: rectangle, scale: scale, samples: try reader.cardinal())
        }
    }
#endif
