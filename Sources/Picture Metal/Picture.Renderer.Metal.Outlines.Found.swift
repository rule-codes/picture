#if Metal && canImport(Metal)
    import Cache
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Outlines {
        /// The outlines found for a shape's four keys.
        struct Found: Sendable {
            var fill: Outline?
            var rings: Outline?
            var stroke: Outline?
            var pieces: Outline?
        }
    }
#endif
