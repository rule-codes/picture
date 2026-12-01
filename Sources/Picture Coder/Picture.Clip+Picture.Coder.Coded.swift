#if Coder
    public import Picture

    extension Picture.Clip: Picture.Coder.Coded {
        public func write(into writer: inout Picture.Coder.Writer) throws(Picture.Coder.Error) {
            writer.path(path)
            writer.rule(rule)
        }

        public init(from reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) {
            let path = try reader.path()
            self.init(path, rule: try reader.rule())
        }
    }
#endif
