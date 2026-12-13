#if WebGPU
    import Picture
    import Picture_CPU

    extension Picture.Renderer.WebGPU.Covered {
        struct Held {
            let key: Key
            let covered: [Picture.Renderer.WebGPU.Covered]
            var spots: [Picture.Renderer.WebGPU.Atlas.Spot?]?
            var seen: Int
        }
    }
#endif
