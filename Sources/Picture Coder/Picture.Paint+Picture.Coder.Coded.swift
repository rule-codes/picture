#if Coder
    public import Picture

    extension Picture.Paint: Picture.Coder.Coded {
        public func write(into writer: inout Picture.Coder.Writer) throws(Picture.Coder.Error) {
            switch self {
            case .solid(let color):
                writer.tag(0)
                writer.color(color)

            case .linear(let linear):
                writer.tag(1)
                try writer.write(linear)

            case .radial(let radial):
                writer.tag(2)
                try writer.write(radial)

            case .image(let image):
                writer.tag(3)
                try writer.write(image)
            }
        }

        public init(from reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) {
            switch try reader.tag() {
            case 0: self = .solid(try reader.color())
            case 1: self = .linear(try reader.read())
            case 2: self = .radial(try reader.read())
            case 3: self = .image(try reader.read())
            case let other: throw .unknown(case: other, of: "Picture.Paint")
            }
        }
    }
#endif
