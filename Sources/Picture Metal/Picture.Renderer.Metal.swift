#if Metal && canImport(Metal)
    public import Picture
    import Picture_CPU
    public import Picture_Drawing

    extension Picture.Renderer {
        public enum Metal {}
    }

    extension Picture.Renderer.Metal {
        public static var edition: Swift.String {
            "Picture Metal 23, Picture CPU \(Picture.Renderer.CPU.edition)"
        }
    }

    extension Picture.Renderer.Metal {
        public typealias Fallback = Picture.Drawing.Fallback
    }
#endif
