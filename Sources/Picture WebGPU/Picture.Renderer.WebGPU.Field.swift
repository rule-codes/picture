#if WebGPU
    import Picture
    import Picture_CPU

    extension Picture.Renderer.WebGPU {
        /// What a field of noise over a frame of raster space follows from: the stage that fills it, the frame, and
        /// every value the stage is handed. Two effects with equal fields read the same noise, so the texture
        /// filled for the first serves the second, in the same picture or the next.
        struct Field: Hashable {
            let stage: Swift.String
            let frame: Picture.Renderer.CPU.Box
            let values: [UInt32]
        }
    }
#endif
