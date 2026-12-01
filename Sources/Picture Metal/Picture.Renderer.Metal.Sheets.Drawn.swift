#if Metal && canImport(Metal)
    import Cache
    import Hash_Table_Primitive
    import Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Sheets {
        struct Drawn: Hashable, Sendable {
            let transform: Picture.Transform
            let target: Picture.Renderer.CPU.Box
            let studio: Picture.Studio
            let layer: Picture.Layer
        }
    }
#endif
