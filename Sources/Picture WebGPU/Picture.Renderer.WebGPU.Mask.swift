#if WebGPU
    import Picture
    import Picture_CPU

    extension Picture.Renderer.WebGPU {
        /// A clip's share of each pixel of a box, at a place of the heap.
        struct Mask {
            let box: Picture.Renderer.CPU.Box
            let place: UInt32
        }
    }
#endif
