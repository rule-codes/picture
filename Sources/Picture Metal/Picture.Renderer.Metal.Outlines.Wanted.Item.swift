#if Metal && canImport(Metal)
    import Cache
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Outlines.Wanted {
        /// One outline: its key, and what it is made of.
        struct Item: Sendable {
            let key: Picture.Renderer.Metal.Outlines.Key
            let transform: Picture.Transform
            /// The part of a picture the shape stands in, by its place among `parts`, or nil outside any.
            let part: Int?
        }
    }
#endif
