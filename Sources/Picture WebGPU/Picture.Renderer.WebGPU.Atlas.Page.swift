#if WebGPU
    import Picture
    import Picture_CPU

    extension Picture.Renderer.WebGPU.Atlas {
        struct Page {
            var ends: [SIMD4<Float>] = []
            var parts: [SIMD4<Int32>] = []
            var patches: [SIMD4<Int32>] = []
            var starts: [Int32] = []
            var values: [Float] = []
        }
    }
#endif
