#if Coder
    public import Byte
    public import Coder
    public import Picture

    extension Picture {
        /// A picture's canonical byte form, written and read back: the same picture gives the same bytes in every
        /// process and on every machine, and the bytes read back give a picture that writes them again.
        ///
        /// Every part is written as its stored values in a fixed order: a case as one byte, a count or a whole
        /// number as eight bytes, little-endian, a `Double` as its bit pattern in eight bytes and a `Float` in
        /// four, little-endian, a truth value as one byte, a text as its count and its UTF-8, and an optional as
        /// one byte, 0 for nil and 1 before its value. Values that are equal but held differently (`0.0` and
        /// `-0.0`, two NaNs) are written as they are held. An image drawn from a drawing is written as the
        /// drawing's kind and its own form, and is read back only by a coder that knows that kind
        /// (`Picture.Coder.Drawing`); a drawing without a form cannot be written.
        /// A drawing equal to one already written in full is written as that one's place, counted in the order
        /// their forms ended: equal drawings are read back as one, held as the first was.
        public struct Coder: Coding, Sendable {
            /// The kinds of drawing this coder reads back, besides `Picture.Image.Part`.
            public let drawings: [any Drawing.Type]

            public init<each Kind: Drawing>(drawings: repeat (each Kind).Type) {
                self.drawings = Picture.Coder.kinds(repeat each drawings)
            }
        }
    }

    extension Picture.Coder {
        /// The kinds of drawing given, in order, as a list.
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
        /// The picture's canonical byte form, `Picture.Coder` of it, or the failure of a drawing without one.
        public func bytes() throws(Picture.Coder.Error) -> [Byte] {
            var writer = Picture.Coder.Writer()
            try write(into: &writer)
            return writer.bytes
        }

        /// The picture whose canonical byte form these bytes are, all of them, read with the drawings given.
        public init<each Kind: Picture.Coder.Drawing>(bytes: [Byte], drawings: repeat (each Kind).Type) throws(Picture.Coder.Error) {
            var reader = Picture.Coder.Reader(bytes[...], drawings: repeat each drawings)
            self = try Picture(from: &reader)
            guard reader.bytes.isEmpty else { throw .trailing(reader.bytes.count) }
        }
    }
#endif
