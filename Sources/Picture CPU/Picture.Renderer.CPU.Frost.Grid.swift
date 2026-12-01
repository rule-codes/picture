#if CPU
    package import Picture

    extension Picture.Renderer.CPU.Frost {
        /// The grid a frost of a deviation in pixels is kept on over an area: the box it covers in the raster, how
        /// many pixels a step of it is, its size, and the deviation left to blur on it, in steps.
        package struct Grid {
            package let box: Picture.Renderer.CPU.Box
            package let factor: Int
            package let width: Int
            package let height: Int
            package let deviation: Double
        }
    }

    extension Picture.Renderer.CPU.Frost.Grid {
        package init(over area: Picture.Renderer.CPU.Box, deviation: Double) {
            let sigma = deviation.isFinite ? Swift.max(deviation, 0) : 0
            let factor = sigma >= 6 ? Swift.min(Swift.max(Int(sigma / 3), 1), 8) : 1
            let reach = Int((sigma * 4).rounded(.up)) + 2 * factor
            var grown = area.expanded(reach, reach)
            grown.left -= ((grown.left % factor) + factor) % factor
            grown.top -= ((grown.top % factor) + factor) % factor
            self.init(
                box: grown,
                factor: factor,
                width: (grown.width + factor - 1) / factor,
                height: (grown.height + factor - 1) / factor,
                deviation: factor > 1 ? (Swift.max(sigma * sigma / Double(factor * factor) - 0.25, 0)).squareRoot() : sigma
            )
        }
    }
#endif
