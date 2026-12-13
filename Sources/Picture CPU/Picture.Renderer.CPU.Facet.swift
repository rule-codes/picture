#if CPU
    import Picture

    extension Picture.Renderer.CPU {
        struct Facet {
            let shade: Picture.Scene.Material.Shade.Prepared
            let ramp: Int
            let eye: Matrix<4, 4, Double>
            let normals: InlineArray<3, Vector<3, Double>>
            let divisors: InlineArray<3, Double>
        }
    }

    extension Picture.Renderer.CPU.Facet {
        func pixel(_ weights: InlineArray<3, Double>, _ ramp: Picture.Gradient.Ramp) -> Picture.Pixel {
            guard let shares = Raster<Double>.Facet<Double>.shares(weights, over: divisors) else { return ramp.pixel(at: 0) }
            let mixed = Vector<3, Double>([
                shares[0] * normals[0][0] + shares[1] * normals[1][0] + shares[2] * normals[2][0],
                shares[0] * normals[0][1] + shares[1] * normals[1][1] + shares[2] * normals[2][1],
                shares[0] * normals[0][2] + shares[1] * normals[1][2] + shares[2] * normals[2][2],
            ])
            let normal = Picture.Scene.Camera.direction(mixed, through: eye)
            return ramp.pixel(at: Float(shade.light(facing: normal)))
        }
    }
#endif
