#if FileCache
    public import File_Cache
    public import Picture
    import Picture_Coder
    import Picture_CPU

    extension Picture {
        public struct Store: Sendable {
            public let cache: File.Cache

            public let edition: Swift.String

            public init(_ cache: File.Cache, edition: Swift.String) {
                self.cache = cache
                self.edition = edition
            }
        }
    }

    extension Picture.Store {
        public static func cpu(_ cache: File.Cache) -> Self {
            Self(cache, edition: "Picture CPU \(Picture.Renderer.CPU.edition)")
        }
    }

    extension Picture.Store {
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
        static let format: UInt64 = 6
    }
#endif
