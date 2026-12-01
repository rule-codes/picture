#if WebGPU
    import Picture
    import Picture_CPU

    extension Picture.Renderer.WebGPU.Covered {
        /// What was worked out for the shapes of one key: the key, what their paints cover, where each one's
        /// coverage lies in the atlas while its page holds it, and the number of the picture that showed the key
        /// last.
        struct Held {
            let key: Key
            let covered: [Picture.Renderer.WebGPU.Covered]
            var spots: [Picture.Renderer.WebGPU.Atlas.Spot?]?
            var seen: Int
        }
    }
#endif
