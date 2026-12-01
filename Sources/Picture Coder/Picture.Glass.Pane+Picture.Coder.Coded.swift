#if Coder
    public import Picture

    extension Picture.Glass.Pane: Picture.Coder.Coded {
        public func write(into writer: inout Picture.Coder.Writer) throws(Picture.Coder.Error) {
            writer.region(region)
            try writer.write(glass)
            writer.double(thickness)
            writer.double(rim)
            writer.double(profile)
            writer.double(distance)
            try writer.write(shadows)
        }

        public init(from reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) {
            let region = try reader.region()
            let glass = try reader.read(Picture.Glass.self)
            let (thickness, rim, profile, distance) = (try reader.double(), try reader.double(), try reader.double(), try reader.double())
            let shadows = try reader.array(Picture.Glass.Shadow.self)
            self.init(region, glass: glass, thickness: thickness, rim: rim, profile: profile, distance: distance, shadows: shadows)
        }
    }
#endif
