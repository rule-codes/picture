#if Coder
    public import Picture

    extension Picture.Paint.Radial: Picture.Coder.Coded {
        public func write(into writer: inout Picture.Coder.Writer) throws(Picture.Coder.Error) {
            writer.point(center)
            writer.double(radius)
            try writer.write(gradient)
        }

        public init(from reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) {
            let center = try reader.point()
            let radius = try reader.double()
            self.init(center: center, radius: radius, try reader.read(Picture.Gradient.self))
        }
    }
#endif
