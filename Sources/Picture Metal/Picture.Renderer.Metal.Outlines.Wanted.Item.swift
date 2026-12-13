#if Metal && canImport(Metal)
    import Cache
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Outlines.Wanted {
        struct Item: Sendable {
            let key: Picture.Renderer.Metal.Outlines.Key
            let transform: Picture.Transform
            let part: Int?
        }
    }
#endif
