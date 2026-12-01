#if Coder
    public import Picture

    extension Picture.Group: Picture.Coder.Coded {
        public func write(into writer: inout Picture.Coder.Writer) throws(Picture.Coder.Error) {
            try writer.write(content)
            writer.matrix(transform)
            try writer.write(clip)
            try writer.optional(studio) { (writer: inout Picture.Coder.Writer, studio) throws(Picture.Coder.Error) in writer.studio(studio) }
        }

        public init(from reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) {
            let content = try reader.read(Picture.self)
            let transform: Picture.Transform = try reader.matrix()
            let clip = try reader.optional(Picture.Clip.self)
            let studio = try reader.optional { (reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) in try reader.studio() }
            self.init(content, transform: transform, clip: clip, studio: studio)
        }
    }
#endif
