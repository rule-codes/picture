#if WebGPU
    import Picture
    import Picture_CPU

    extension Picture.Renderer.WebGPU {
        struct Mask {
            let box: Picture.Renderer.CPU.Box
            let place: UInt32
        }
    }
#endif
