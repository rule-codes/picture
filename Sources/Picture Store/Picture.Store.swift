#if FileCache
    public import File_Cache
    public import Picture
    import Picture_Coder
    import Picture_CPU

    extension Picture {
        /// What was made of drawn pictures, kept in a `File.Cache` under a key of what decides it: the picture, the
        /// raster's size and the colour it held before drawing, the edition of the renderer that drew it, and the
        /// form the caller made of the drawn raster, such as a PNG or a frame's 8-bit pixels. A picture is a value,
        /// so the same key is the same bytes, and a later run can read them back from the cache instead of drawing.
        public struct Store: Sendable {
            /// Where what was made is kept and read back from.
            public let cache: File.Cache

            /// The renderer and its edition, as part of every key: a renderer whose drawing changes must name
            /// another edition, or the store gives back what the old one drew.
            public let edition: Swift.String

            public init(_ cache: File.Cache, edition: Swift.String) {
                self.cache = cache
                self.edition = edition
            }
        }
    }

    extension Picture.Store {
        /// A store in a cache for pictures drawn by `Picture.Renderer.cpu` of this package, at the edition of its
        /// drawing.
        public static func cpu(_ cache: File.Cache) -> Self {
            Self(cache, edition: "Picture CPU \(Picture.Renderer.CPU.edition)")
        }
    }

    extension Picture.Store {
        /// The key of what is made in `form` of a picture drawn into a raster of a size that holds one colour
        /// throughout before drawing, or nil when the picture has no canonical byte form (an image drawn from a
        /// drawing that has none), so that it is never kept.
        ///
        /// The key is the SHA-256 of, in this order: the store's format, its edition, the form, the width and the
        /// height, the colour's four channels, and the picture's canonical byte form (`Picture.Coder`), each number
        /// little-endian.
        public func key(
            _ picture: borrowing Picture,
            width: Cardinal,
            height: Cardinal,
            over ground: Picture.Pixel,
            form: Swift.String
        ) -> File.Cache.Key? {
            var writer = Picture.Coder.Writer.digesting()
            writer.text("Picture.Store")
            writer.number(Self.format)
            writer.text(edition)
            writer.text(form)
            writer.number(UInt64(Int(clamping: width)))
            writer.number(UInt64(Int(clamping: height)))
            for channel in [ground.color.red, ground.color.green, ground.color.blue, ground.alpha] { writer.float(channel) }
            do throws(Picture.Coder.Error) {
                try picture.write(into: &writer)
            } catch {
                return nil
            }
            return File.Cache.Key(digest: writer.digest())
        }
    }

    extension Picture.Store {
        /// The format of a picture's key, which every key begins with: raised whenever what a key is made of
        /// changes, so entries kept under an earlier format are simply missed. 5 since a key is made of the
        /// picture's canonical byte form rather than of its reflection; 6 since that form writes equal drawings in full once.
        static let format: UInt64 = 6
    }
#endif
