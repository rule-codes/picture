#if Metal && canImport(Metal)
    import Cache
    import Hash_Table_Primitive
    import Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Sheets {
        /// A layer's sheet, with the displacement its composite still applies.
        struct Kept {
            let sheet: Picture.Renderer.Metal.Canvas
            let last: Picture.Renderer.Metal.Drawing.Deferred?
        }
    }
#endif
