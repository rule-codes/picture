#if Metal && canImport(Metal)
    import Hash
    import Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Drawing {
        struct Block {
            var origin: SIMD4<UInt32>
            var size: SIMD4<Int32>
        }
    }
#endif
