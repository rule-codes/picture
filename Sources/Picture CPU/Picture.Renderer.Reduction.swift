#if CPU
    package import Picture

    extension Picture.Renderer {
        /// How a GPU renderer spreads a wide blur of a sheet over a box on a grid made smaller along each axis, whose
        /// blocks begin at multiples of the factor in raster space so that they stand still when the box moves: the
        /// sheet averaged over blocks, blurred on the grid by a deviation that leaves out what the averaging and the
        /// bilinear read back add, and read back at each pixel's centre. It differs from the blur at full size by
        /// a little in a wide blur's slow change, and costs a fraction of it.
        package struct Reduction {
            /// How many times smaller the grid is along each axis.
            package let factors: (across: Int, down: Int)
            /// The spreads on the grid.
            package let across: Picture.Renderer.CPU.Spread
            package let down: Picture.Renderer.CPU.Spread
            /// The grid's first corner in raster space, and its blocks.
            package let left: Int
            package let top: Int
            package let columns: Int
            package let rows: Int
        }
    }

    extension Picture.Renderer.Reduction {
        /// The deviation in pixels from which a blur along an axis is spread on a grid made smaller.
        package static let reducing: Double = 8

        /// The least deviation a blur keeps on the smaller grid, in its pixels.
        package static let kept: Double = 4

        /// How many times smaller the grid of a blur of a deviation in pixels is along its axis: 1 below
        /// `reducing`, and above it the largest power of two that leaves at least `kept` pixels of deviation.
        package static func factor(_ deviation: Double) -> Int {
            guard deviation >= reducing else { return 1 }
            var factor = 1
            while deviation / Double(factor * 2) >= kept { factor *= 2 }
            return factor
        }

        /// The reduction of a blur under a transform over a box; nil where neither axis is wide enough.
        package init?(_ blur: Picture.Effect.Blur, under transform: Picture.Transform, over box: Picture.Renderer.CPU.Box) throws(Picture.Renderer.Error) {
            let deviations = (
                blur.deviation * (transform[0, 0] * transform[0, 0] + transform[0, 1] * transform[0, 1]).squareRoot(),
                blur.deviation * (transform[1, 0] * transform[1, 0] + transform[1, 1] * transform[1, 1]).squareRoot()
            )
            let factors = (Self.factor(deviations.0), Self.factor(deviations.1))
            guard factors.0 > 1 || factors.1 > 1 else { return nil }
            func remaining(_ deviation: Double, _ factor: Int) -> Double {
                guard factor > 1 else { return deviation }
                let f = Double(factor)
                let added = (f * f - 1) / 12 + f * f / 6
                return (Swift.max(deviation * deviation - added, 0)).squareRoot() / f
            }
            guard
                let across = Picture.Renderer.CPU.Spread(deviation: remaining(deviations.0, factors.0)),
                let down = Picture.Renderer.CPU.Spread(deviation: remaining(deviations.1, factors.1))
            else { throw .unsupported }
            func aligned(_ value: Int, _ factor: Int) -> Int {
                value >= 0 ? value / factor * factor : -((-value + factor - 1) / factor * factor)
            }
            let left = aligned(box.left - (across.reach + 2) * factors.0, factors.0)
            let top = aligned(box.top - (down.reach + 2) * factors.1, factors.1)
            self.factors = factors
            self.across = across
            self.down = down
            self.left = left
            self.top = top
            self.columns = (box.right + (across.reach + 2) * factors.0 - left + factors.0 - 1) / factors.0
            self.rows = (box.bottom + (down.reach + 2) * factors.1 - top + factors.1 - 1) / factors.1
        }
    }
#endif
