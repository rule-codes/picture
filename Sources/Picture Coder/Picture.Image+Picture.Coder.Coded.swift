#if Coder
    public import Picture

    extension Picture.Image: Picture.Coder.Coded {
        /// The image's pixels or its drawing, its placement, its sampling and its edge. A drawing is written as its
        /// kind and its own form the first time in a byte form, and as the number of that first time after it; one
        /// that has no form cannot be written.
        public func write(into writer: inout Picture.Coder.Writer) throws(Picture.Coder.Error) {
            switch content {
            case .pixels(let raster):
                writer.tag(0)
                writer.raster(raster)

            case .drawing(let source):
                if let place = writer.sources[source] {
                    writer.tag(2)
                    writer.count(Cardinal(UInt(place)))
                    break
                }
                guard let drawing = source.drawing as? any Picture.Coder.Drawing else {
                    throw .unwritable(Swift.String(reflecting: type(of: source.drawing)))
                }
                writer.tag(1)
                writer.text(type(of: drawing).kind)
                try drawing.write(into: &writer)
                writer.sources[source] = writer.sources.count
            }
            writer.matrix(placement)
            writer.sampling(sampling)
            writer.edge(edge)
        }

        public init(from reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) {
            let content: Content
            switch try reader.tag() {
            case 0:
                content = .pixels(try reader.raster())

            case 1:
                let kind = try reader.text()
                guard let type = reader.drawings[kind] else { throw .drawing(kind) }
                let source = Source(try Self.drawing(type, from: &reader))
                reader.sources.append(source)
                content = .drawing(source)

            case 2:
                let place = try reader.number()
                guard place < UInt64(reader.sources.count) else { throw .invalid("drawing's place") }
                content = .drawing(reader.sources[Int(place)])

            case let other:
                throw .unknown(case: other, of: "Picture.Image")
            }
            let placement: Matrix<3, 3, Double> = try reader.matrix()
            let sampling = try reader.sampling()
            let edge = try reader.edge()
            self.init(Raster(width: .zero, height: .zero, repeating: .transparent), placement: placement, sampling: sampling, edge: edge)
            self.content = content
        }

        static func drawing<Value: Picture.Coder.Drawing>(_ type: Value.Type, from reader: inout Picture.Coder.Reader) throws(Picture.Coder.Error) -> Value {
            try Value(from: &reader)
        }
    }
#endif
