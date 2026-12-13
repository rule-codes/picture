#if CPU
    import Picture

    extension Picture.Renderer.CPU.Tiles {
        struct Lit {
            let x: Double
            let y: Double
            let radius: Double
            let reach: Double
            let pixel: Picture.Pixel
        }
    }
#endif
