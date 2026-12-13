#if CPU
    import Picture

    extension Picture.Renderer.CPU.Hit {
        struct Nearest {
            var triangle: Int
            var depth: Double
        }
    }

    extension Picture.Renderer.CPU.Hit.Nearest {
        static var none: Self { Self(triangle: -1, depth: .infinity) }
    }
#endif
