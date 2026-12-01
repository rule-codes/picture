#if CPU
    public import Picture

    extension Picture.Renderer {
        /// The renderer in pure Swift: it draws into a copy of the raster's pixels and puts the copy in place only
        /// when the whole picture is drawn. It keeps up to 2²⁵ pixels of what it draws for images that name their
        /// picture.
        public static var cpu: Self {
            cpu(keeping: Cardinal(UInt(CPU.keeping)))
        }

        /// The renderer in pure Swift, keeping at most `pixels` pixels of what it draws for images that name their
        /// picture while it draws one picture, and nothing from one picture to the next: a run of pictures that
        /// share images is drawn through `Picture.Drawing.cpu`. A pixel is 16 bytes.
        public static func cpu(keeping pixels: Cardinal) -> Self {
            cpu(bound: Int(clamping: pixels))
        }

        /// A renderer that draws each picture alone, on the calling thread, starting from the kept images in
        /// `kept`: a copy of its own for every picture, so what it draws beyond them is not kept.
        package static func cpu(_ kept: CPU.Cache, studio: Picture.Studio = .dark) -> Self {
            Self(render: { (picture: borrowing Picture, raster: inout Raster<Picture.Pixel>) throws(Picture.Renderer.Error) in
                var cache = kept
                try CPU.render(picture, into: &raster, kept: &cache, studio: studio)
            })
        }

        /// A renderer that draws each picture alone, on the calling thread, keeping nothing between pictures.
        static func cpu(bound: Int, studio: Picture.Studio = .dark) -> Self {
            cpu(CPU.Cache(bound: bound), studio: studio)
        }
    }
#endif
