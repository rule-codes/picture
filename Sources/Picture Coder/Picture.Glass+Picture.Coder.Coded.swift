#if Coder
    public import Picture

    extension Picture.Glass: Picture.Coder.Coded {
        public func write(into writer: inout Picture.Coder.Writer) throws(Picture.Coder.Error) {
            switch surface {
            case .skin(let bend):
                writer.tag(0)
                writer.double(bend)

            case .body(let body):
                writer.tag(1)
                writer.cauchy(body.medium)
            }
            writer.color(tint)
            writer.double(frost)
            writer.double(gain)
            writer.double(saturation)
            try writer.optional(adaptation) { (writer: inout Picture.Coder.Writer, adaptation) throws(Picture.Coder.Error) in
                writer.color(adaptation.color)
                writer.double(adaptation.strength)
            }
        }

        public init(from reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) {
            let surface: Surface
            switch try reader.tag() {
            case 0:
                surface = .skin(bend: try reader.double())

            case 1:
                var body = Body()
                body.medium = try reader.cauchy()
                surface = .body(body)

            case let other:
                throw .unknown(case: other, of: "Picture.Glass.Surface")
            }
            let tint = try reader.color()
            let (frost, gain, saturation) = (try reader.double(), try reader.double(), try reader.double())
            let adaptation = try reader.optional { (reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) in
                let color = try reader.color()
                return Adaptation(toward: color, strength: try reader.double())
            }
            self.init(surface, tint: tint, frost: frost, gain: gain, saturation: saturation, adaptation: adaptation)
        }
    }
#endif
