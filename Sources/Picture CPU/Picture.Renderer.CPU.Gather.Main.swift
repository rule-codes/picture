#if CPU
    import Picture

    extension Picture.Renderer.CPU.Gather {
        struct Main {
            let leaf: Picture.Glass.Trace.Leaf
            let share: Double
            let mirror: Picture.Pixel
            let coat: Double
        }
    }
#endif
