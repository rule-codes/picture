#if Coder
    public import Picture

    extension Picture.Layer: Picture.Coder.Coded {
        public func write(into writer: inout Picture.Coder.Writer) throws(Picture.Coder.Error) {
            try writer.write(content)
            try writer.write(effects)
            writer.float(opacity)
            writer.blend(blend)
            writer.operator(`operator`)
        }

        public init(from reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) {
            let content = try reader.read(Picture.self)
            let effects = try reader.array(Picture.Effect.self)
            let opacity = try reader.float()
            let blend = try reader.blend()
            self.init(content, effects: effects, opacity: opacity, blend: blend, operator: try reader.operator())
        }
    }
#endif
