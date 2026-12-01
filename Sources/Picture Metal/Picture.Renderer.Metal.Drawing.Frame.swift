#if Metal && canImport(Metal)
    import Picture

    extension Picture.Renderer.Metal.Drawing {
        /// Where a resolve works, field for field as `Frame` in the kernels' source.
        struct Frame {
            var canvasBox: SIMD4<Int32>
            var visit: SIMD4<Int32>
            var maskBox: SIMD4<Int32>
            var shape: SIMD4<Int32>
        }
    }
#endif
