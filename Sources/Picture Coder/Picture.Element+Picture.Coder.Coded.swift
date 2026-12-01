#if Coder
    public import Picture

    extension Picture.Element: Picture.Coder.Coded {
        public func write(into writer: inout Picture.Coder.Writer) throws(Picture.Coder.Error) {
            switch self {
            case .shape(let shape):
                writer.tag(0)
                try writer.write(shape)

            case .sprites(let sprites):
                writer.tag(1)
                try writer.write(sprites)

            case .scene(let scene):
                writer.tag(2)
                try writer.write(scene)

            case .group(let group):
                writer.tag(3)
                try writer.write(group)

            case .layer(let layer):
                writer.tag(4)
                try writer.write(layer)

            case .pane(let pane):
                writer.tag(5)
                try writer.write(pane)
            }
        }

        public init(from reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) {
            switch try reader.tag() {
            case 0: self = .shape(try reader.read())
            case 1: self = .sprites(try reader.read())
            case 2: self = .scene(try reader.read())
            case 3: self = .group(try reader.read())
            case 4: self = .layer(try reader.read())
            case 5: self = .pane(try reader.read())
            case let other: throw .unknown(case: other, of: "Picture.Element")
            }
        }
    }
#endif
