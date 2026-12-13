#if WebGPU
    import Picture
    import Picture_CPU

    extension Picture.Renderer.WebGPU {
        struct State {
            var cpu: Picture.Renderer.CPU.State
            var mask: Mask?
        }
    }
#endif
