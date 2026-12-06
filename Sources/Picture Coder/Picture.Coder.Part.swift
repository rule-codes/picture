#if Coder
    public import Byte
    public import Coder
    public import Picture

    extension Picture.Coder {
        /// The coder of one part of a picture in its canonical byte form, as `Picture.Coder` codes a whole one.
        public struct Part<Value: Coded>: Coding, Sendable {
            /// The kinds of drawing this coder reads back, besides `Picture.Image.Part`.
            public let drawings: [any Drawing.Type]

            public init<each Kind: Drawing>(drawings: repeat (each Kind).Type) {
                self.drawings = Picture.Coder.kinds(repeat each drawings)
            }
        }
    }

    extension Picture.Coder.Part {
        public typealias Input = ArraySlice<Byte>

        public typealias Output = Value

        public typealias Buffer = [Byte]

        public typealias Failure = Picture.Coder.Error
    }

    extension Picture.Coder.Part {
        public borrowing func parse(_ input: inout ArraySlice<Byte>) throws(Picture.Coder.Error) -> Value {
            var reader = Picture.Coder.Reader(input)
            for drawing in drawings { reader.drawings[drawing.kind] = drawing }
            let value = try Value(from: &reader)
            input = reader.bytes
            return value
        }

        public borrowing func serialize(_ output: borrowing Value, into buffer: inout [Byte]) throws(Picture.Coder.Error) {
            var writer = Picture.Coder.Writer(buffer)
            buffer = []
            defer { buffer = writer.bytes }
            try output.write(into: &writer)
        }
    }
#endif
