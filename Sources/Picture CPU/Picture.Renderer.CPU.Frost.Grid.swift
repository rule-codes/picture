#if CPU
    package import Picture

    extension Picture.Renderer.CPU.Frost {
        package struct Grid {
            package let box: Picture.Renderer.CPU.Box
            package let factor: Int
            package let width: Int
            package let height: Int
            package let deviation: Double
        }
    }

    extension Picture.Renderer.CPU.Frost.Grid {
        package init(over area: Picture.Renderer.CPU.Box, deviation: Double) throws(Picture.Renderer.Error) {
            let sigma = deviation.isFinite ? Swift.max(deviation, 0) : 0
            let factor = sigma >= 6 ? Swift.min(Swift.max(Picture.Renderer.CPU.Box.held((sigma / 3).rounded(.down)), 1), 8) : 1
            let reach = Picture.Renderer.CPU.Box.pixels(sigma * 4) + 2 * factor
            let wide = area.expanded(reach, reach)
            let grown = Picture.Renderer.CPU.Box(
                left: wide.left - ((wide.left % factor) + factor) % factor,
                top: wide.top - ((wide.top % factor) + factor) % factor,
                right: wide.right,
                bottom: wide.bottom
            )
            let small = Picture.Renderer.CPU.Box(
                left: 0,
                top: 0,
                right: (grown.width &+ (factor - 1)) / factor,
                bottom: (grown.height &+ (factor - 1)) / factor
            )
            guard small.area <= Picture.Renderer.CPU.limit else { throw .unsupported }
            self.init(
                box: grown,
                factor: factor,
                width: small.width,
                height: small.height,
                deviation: factor > 1 ? (Swift.max(sigma * sigma / Double(factor * factor) - 0.25, 0)).squareRoot() : sigma
            )
        }
    }
#endif
