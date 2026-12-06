#if WebGPU
    import Picture
    import Picture_CPU

    extension Picture.Renderer.WebGPU.Atlas {
        /// What the GPU draws a page from: the ends of every edge with the part of its shape, and the parts whose
        /// values were worked out beforehand, with where each one's values begin.
        struct Page {
            var ends: [SIMD4<Float>] = []
            var parts: [SIMD4<Int32>] = []
            var patches: [SIMD4<Int32>] = []
            var starts: [Int32] = []
            var values: [Float] = []
        }
    }
#endif
