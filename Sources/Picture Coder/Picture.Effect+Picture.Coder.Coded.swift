#if Coder
    public import Picture

    extension Picture.Effect: Picture.Coder.Coded {
        public func write(into writer: inout Picture.Coder.Writer) throws(Picture.Coder.Error) {
            switch self {
            case .blur(let blur):
                writer.tag(0)
                writer.double(blur.deviation)

            case .zoom(let zoom):
                writer.tag(1)
                writer.point(zoom.center)
                writer.double(zoom.amount)

            case .chromatic(let chromatic):
                writer.tag(2)
                writer.vector(chromatic.red)
                writer.vector(chromatic.green)
                writer.vector(chromatic.blue)

            case .pixelation(let pixelation):
                writer.tag(3)
                writer.point(pixelation.origin)
                writer.double(pixelation.width)
                writer.double(pixelation.height)

            case .kaleidoscope(let kaleidoscope):
                writer.tag(4)
                writer.point(kaleidoscope.center)
                writer.cardinal(kaleidoscope.segments)
                writer.tagged(kaleidoscope.rotation)
                try writer.optional(kaleidoscope.seam) { (writer: inout Picture.Coder.Writer, seam) throws(Picture.Coder.Error) in
                    writer.color(seam.color)
                    writer.double(seam.width)
                }
                try writer.write(kaleidoscope.spokes)

            case .displacement(let displacement):
                writer.tag(5)
                writer.key(displacement.seed)
                writer.double(displacement.frequency)
                writer.double(displacement.amplitude)
                writer.double(displacement.phase)

            case .swirl(let swirl):
                writer.tag(6)
                writer.point(swirl.center)
                writer.double(swirl.radius)
                writer.tagged(swirl.angle)

            case .grain(let grain):
                writer.tag(7)
                writer.key(grain.seed)
                writer.double(grain.amount)
                writer.double(grain.size)

            case .threshold(let threshold):
                writer.tag(8)
                writer.float(threshold.level)
                writer.float(threshold.knee)
            }
        }

        public init(from reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) {
            switch try reader.tag() {
            case 0:
                self = .blur(Blur(deviation: try reader.double()))

            case 1:
                let center = try reader.point()
                self = .zoom(Zoom(center: center, amount: try reader.double()))

            case 2:
                let (red, green, blue): (Vector<2, Double>, Vector<2, Double>, Vector<2, Double>) = (try reader.vector(), try reader.vector(), try reader.vector())
                self = .chromatic(Chromatic(red: red, green: green, blue: blue))

            case 3:
                let origin = try reader.point()
                let width = try reader.double()
                self = .pixelation(Pixelation(origin: origin, width: width, height: try reader.double()))

            case 4:
                let center = try reader.point()
                let segments = try reader.cardinal()
                let rotation: Angle.Radian.Value<Double> = try reader.tagged()
                let seam = try reader.optional { (reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) in
                    let color = try reader.color()
                    return Kaleidoscope.Seam(color, width: try reader.double())
                }
                let spokes = try reader.optional(Picture.Color.self)
                self = .kaleidoscope(Kaleidoscope(center: center, segments: segments, rotation: rotation, seam: seam, spokes: spokes))

            case 5:
                let seed = try reader.key()
                let (frequency, amplitude, phase) = (try reader.double(), try reader.double(), try reader.double())
                self = .displacement(Displacement(seed: seed, frequency: frequency, amplitude: amplitude, phase: phase))

            case 6:
                let center = try reader.point()
                let radius = try reader.double()
                self = .swirl(Swirl(center: center, radius: radius, angle: try reader.tagged()))

            case 7:
                let seed = try reader.key()
                let amount = try reader.double()
                self = .grain(Grain(seed: seed, amount: amount, size: try reader.double()))

            case 8:
                let level = try reader.float()
                self = .threshold(Threshold(level: level, knee: try reader.float()))

            case let other:
                throw .unknown(case: other, of: "Picture.Effect")
            }
        }
    }
#endif
