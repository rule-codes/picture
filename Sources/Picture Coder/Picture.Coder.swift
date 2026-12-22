#if Coder
    public import Byte
    public import Coder
    public import Picture

    extension Picture {
        public struct Coder: Coding, Sendable {
            public let drawings: [any Drawing.Type]

            public init<each Kind: Drawing>(drawings: repeat (each Kind).Type) {
                self.drawings = Picture.Coder.kinds(repeat each drawings)
            }
        }
    }

    extension Picture.Coder {
        static func kinds<each Kind: Drawing>(_ drawings: repeat (each Kind).Type) -> [any Drawing.Type] {
            var kinds: [any Drawing.Type] = []
            for drawing in repeat each drawings { kinds.append(drawing) }
            return kinds
        }
    }

    extension Picture.Coder {
        public typealias Input = ArraySlice<Byte>

        public typealias Output = Picture

        public typealias Buffer = [Byte]

        public typealias Failure = Picture.Coder.Error
    }

    extension Picture.Coder {
        public borrowing func parse(_ input: inout ArraySlice<Byte>) throws(Error) -> Picture {
            var reader = Reader(input)
            for drawing in drawings { reader.drawings[drawing.kind] = drawing }
            let picture = try Picture(from: &reader)
            input = reader.bytes
            return picture
        }

        public borrowing func serialize(_ output: borrowing Picture, into buffer: inout [Byte]) throws(Error) {
            var writer = Writer(buffer)
            buffer = []
            defer { buffer = writer.bytes }
            try output.write(into: &writer)
        }
    }

    extension Picture {
        public func bytes() throws(Picture.Coder.Error) -> [Byte] {
            var writer = Picture.Coder.Writer()
            try write(into: &writer)
            return writer.bytes
        }

        public init<each Kind: Picture.Coder.Drawing>(bytes: [Byte], drawings: repeat (each Kind).Type) throws(Picture.Coder.Error) {
            var reader = Picture.Coder.Reader(ArraySlice(bytes), drawings: repeat each drawings)
            self = try Picture(from: &reader)
            guard reader.bytes.isEmpty else { throw .trailing(reader.bytes.count) }
        }
    }
#endif
