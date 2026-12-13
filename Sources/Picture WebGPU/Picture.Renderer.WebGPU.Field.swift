#if WebGPU
    import Picture
    import Picture_CPU

    extension Picture.Renderer.WebGPU {
        struct Field: Hashable {
            let stage: Swift.String
            let frame: Picture.Renderer.CPU.Box
            let values: [UInt32]
        }
    }
#endif
