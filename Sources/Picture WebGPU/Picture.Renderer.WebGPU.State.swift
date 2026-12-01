#if WebGPU
    import Picture
    import Picture_CPU

    extension Picture.Renderer.WebGPU {
        /// Where the drawing of a picture's elements stands: the CPU renderer's state, and the clip's mask on the heap.
        struct State {
            var cpu: Picture.Renderer.CPU.State
            var mask: Mask?
        }
    }
#endif
