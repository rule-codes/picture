#if Metal && canImport(Metal)
    public import Picture
    import Picture_CPU
    public import Picture_Drawing

    extension Picture.Renderer {
        /// The working parts of the renderer on the GPU through Metal, and what it tells of the parts it leaves to
        /// the CPU.
        public enum Metal {}
    }

    extension Picture.Renderer.Metal {
        /// The edition of this renderer's drawing, with that of the renderer in pure Swift it leaves parts to: a store
        /// of frames it draws names this, never the CPU renderer's edition alone, since the two differ by rounding.
        public static var edition: Swift.String {
            "Picture Metal 23, Picture CPU \(Picture.Renderer.CPU.edition)"
        }
    }

    extension Picture.Renderer.Metal {
        /// Why the Metal renderer leaves a part of a picture to the renderer in pure Swift.
        public typealias Fallback = Picture.Drawing.Fallback
    }
#endif
