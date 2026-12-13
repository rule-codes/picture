#if Coder
    public import Picture

    extension Picture.Glass.Pane: Picture.Coder.Coded {
        public func write(into writer: inout Picture.Coder.Writer) throws(Picture.Coder.Error) {
            writer.region(region)
            try writer.write(glass)
            writer.double(thickness)
            writer.double(boundary)
            writer.double(profile)
            writer.double(distance)
            try writer.write(shadows)
        }

        public init(from reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) {
            let region = try reader.region()
            let glass = try reader.read(Picture.Glass.self)
            let (thickness, boundary, profile, distance) = (try reader.double(), try reader.double(), try reader.double(), try reader.double())
            let shadows = try reader.array(Picture.Glass.Shadow.self)
            self.init(region, glass: glass, thickness: thickness, boundary: boundary, profile: profile, distance: distance, shadows: shadows)
        }
    }
#endif
