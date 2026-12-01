#if Coder
    public import Picture

    extension Picture.Scene: Picture.Coder.Coded {
        public func write(into writer: inout Picture.Coder.Writer) throws(Picture.Coder.Error) {
            writer.projection(camera.projection)
            writer.matrix(camera.view)
            writer.rectangle(viewport)
            try writer.write(models)
            try writer.optional(haze) { (writer: inout Picture.Coder.Writer, haze) throws(Picture.Coder.Error) in
                writer.color(haze.color)
                writer.double(haze.density)
            }
            try writer.write(shadows)
        }

        public init(from reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) {
            let projection = try reader.projection()
            let camera = Camera(projection: projection, view: try reader.matrix())
            let viewport = try reader.rectangle()
            let models = try reader.array(Model.self)
            let haze = try reader.optional { (reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) in
                let color = try reader.color()
                return Haze(color, density: try reader.double())
            }
            let shadows = try reader.array(Picture.Glass.Shadow.self)
            self.init(camera: camera, viewport: viewport, models: models, haze: haze, shadows: shadows)
        }
    }
#endif
