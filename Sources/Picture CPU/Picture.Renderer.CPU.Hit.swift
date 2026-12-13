#if CPU
    import Picture

    extension Picture.Renderer.CPU {
        struct Hit {
            var triangle: Int
            var weights: InlineArray<3, Double>
            var depth: Double
        }
    }

    extension Picture.Renderer.CPU.Hit {
        static var none: Self { Self(triangle: -1, weights: [0, 0, 0], depth: .infinity) }
    }
#endif
