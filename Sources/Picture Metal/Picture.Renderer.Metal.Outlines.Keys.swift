#if Metal && canImport(Metal)
    import Cache
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Outlines {
        struct Keys: Sendable {
            var fill: Key?
            var rings: Key?
            var stroke: Key?
            var pieces: Key?
        }
    }
#endif
