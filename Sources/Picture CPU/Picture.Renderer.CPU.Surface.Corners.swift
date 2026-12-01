#if CPU
    import Picture

    extension Picture.Renderer.CPU.Surface {
        /// A glass triangle's corners: at each the mesh's normal and the fourth clip coordinate, by which the
        /// normals are mixed so that they follow perspective, and the corner's place in eye space. It holds plain
        /// numbers only, so a point reads it without copying its glass.
        struct Corners {
            let normals: InlineArray<3, Vector<3, Double>>
            let divisors: InlineArray<3, Double>
            let places: InlineArray<3, Vector<3, Double>>
        }
    }

    extension Picture.Renderer.CPU.Surface.Corners {
        /// The normal in the model's space at a point given by its weights on the corners in the raster's plane:
        /// each corner's weight divided by its own divisor, the three made to add up to one.
        func normal(_ weights: InlineArray<3, Double>) -> Vector<3, Double> {
            guard let shares = Raster<Double>.Facet<Double>.shares(weights, over: divisors) else { return .zero }
            return Vector([
                shares[0] * normals[0][0] + shares[1] * normals[1][0] + shares[2] * normals[2][0],
                shares[0] * normals[0][1] + shares[1] * normals[1][1] + shares[2] * normals[2][1],
                shares[0] * normals[0][2] + shares[1] * normals[1][2] + shares[2] * normals[2][2],
            ])
        }

        /// The place in eye space of a point given by its weights on the corners in the raster's plane, mixed as
        /// the normal is.
        func place(_ weights: InlineArray<3, Double>) -> Vector<3, Double> {
            guard let shares = Raster<Double>.Facet<Double>.shares(weights, over: divisors) else { return .zero }
            return Vector([
                shares[0] * places[0][0] + shares[1] * places[1][0] + shares[2] * places[2][0],
                shares[0] * places[0][1] + shares[1] * places[1][1] + shares[2] * places[2][1],
                shares[0] * places[0][2] + shares[1] * places[1][2] + shares[2] * places[2][2],
            ])
        }
    }
#endif
