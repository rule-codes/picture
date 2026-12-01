#if Coder
    public import Picture

    extension Picture.Scene.Model: Picture.Coder.Coded {
        public func write(into writer: inout Picture.Coder.Writer) throws(Picture.Coder.Error) {
            writer.mesh(mesh)
            writer.matrix(transform)
            switch material {
            case .flat(let color):
                writer.tag(0)
                writer.color(color)

            case .wireframe(let color, let width):
                writer.tag(1)
                writer.color(color)
                writer.double(width)

            case .points(let color, let radius):
                writer.tag(2)
                writer.color(color)
                writer.double(radius)

            case .glass(let glass, let distance):
                writer.tag(3)
                try writer.write(glass)
                writer.double(distance)

            case .shaded(let shade):
                writer.tag(4)
                try writer.write(shade.ramp)
                writer.vector(shade.direction)
                writer.double(shade.sheen)
                writer.double(shade.sharpness)
            }
        }

        public init(from reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) {
            let mesh = try reader.mesh()
            let transform: Matrix<4, 4, Double> = try reader.matrix()
            let material: Picture.Scene.Material
            switch try reader.tag() {
            case 0:
                material = .flat(try reader.color())

            case 1:
                let color = try reader.color()
                material = .wireframe(color, width: try reader.double())

            case 2:
                let color = try reader.color()
                material = .points(color, radius: try reader.double())

            case 3:
                let glass = try reader.read(Picture.Glass.self)
                material = .glass(glass, distance: try reader.double())

            case 4:
                let ramp = try reader.read(Picture.Gradient.self)
                let direction: Vector<3, Double> = try reader.vector()
                let sheen = try reader.double()
                material = .shaded(.init(ramp: ramp, direction: direction, sheen: sheen, sharpness: try reader.double()))

            case let other:
                throw .unknown(case: other, of: "Picture.Scene.Material")
            }
            self.init(mesh, transform: transform, material: material)
        }
    }
#endif
