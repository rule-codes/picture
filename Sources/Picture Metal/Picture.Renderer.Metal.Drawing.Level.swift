#if Metal && canImport(Metal)
    import Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Drawing {
        struct Level {
            var box: SIMD4<Int32> = .zero
            var valid: SIMD4<Int32> = .zero
            var size: SIMD4<Int32> = .zero
        }
    }
#endif
