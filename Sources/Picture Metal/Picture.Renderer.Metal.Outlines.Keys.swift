#if Metal && canImport(Metal)
    import Cache
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Outlines {
        /// The keys a shape's coverage looks its outlines up by: its fill's edges and rings, and its stroke's edges
        /// and pieces, each nil where the shape has no such paint.
        struct Keys: Sendable {
            var fill: Key?
            var rings: Key?
            var stroke: Key?
            var pieces: Key?
        }
    }
#endif
