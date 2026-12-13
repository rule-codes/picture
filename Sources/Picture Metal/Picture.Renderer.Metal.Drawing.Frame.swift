#if Metal && canImport(Metal)
    import Picture

    extension Picture.Renderer.Metal.Drawing {
        struct Frame {
            var canvasBox: SIMD4<Int32>
            var visit: SIMD4<Int32>
            var maskBox: SIMD4<Int32>
            var shape: SIMD4<Int32>
        }
    }
#endif
