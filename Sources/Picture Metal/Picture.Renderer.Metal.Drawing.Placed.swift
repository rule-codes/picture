#if Metal && canImport(Metal)
    import Metal
    import Picture
    import Picture_CPU
    import Picture_Drawing

    extension Picture.Renderer.Metal.Drawing {
        /// Where a pane's places are, laid out as the kernels' `Placed`.
        struct Placed {
            var across: SIMD4<Float>
            var down: SIMD4<Float>
            var shape: SIMD4<Float>
            var counts: SIMD4<Int32>
        }
    }
#endif
