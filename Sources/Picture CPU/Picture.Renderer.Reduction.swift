#if CPU
    package import Picture

    extension Picture.Renderer {
        package struct Reduction {
            package let factors: (across: Int, down: Int)
            package let across: Picture.Renderer.CPU.Spread
            package let down: Picture.Renderer.CPU.Spread
            package let left: Int
            package let top: Int
            package let columns: Int
            package let rows: Int
        }
    }

    extension Picture.Renderer.Reduction {
        package static let reducing: Double = 8

        package static let kept: Double = 4

        package static func factor(_ deviation: Double) -> Int? {
            guard deviation >= reducing else { return 1 }
            guard deviation < Double(Picture.Renderer.CPU.Box.reach) else { return nil }
            return 1 << (deviation / kept).exponent
        }

        package init?(_ blur: Picture.Effect.Blur, under transform: Picture.Transform, over box: Picture.Renderer.CPU.Box) throws(Picture.Renderer.Error) {
            let deviations = (
                blur.deviation * (transform[0, 0] * transform[0, 0] + transform[0, 1] * transform[0, 1]).squareRoot(),
                blur.deviation * (transform[1, 0] * transform[1, 0] + transform[1, 1] * transform[1, 1]).squareRoot()
            )
            guard let first = Self.factor(deviations.0), let second = Self.factor(deviations.1) else { throw .unsupported }
            let factors = (first, second)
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
            let (wide, tall) = (factors.0.trailingZeroBitCount, factors.1.trailingZeroBitCount)
            let margins = (Self.margin(across) << wide, Self.margin(down) << tall)
            let left = ((box.left &- margins.0) >> wide) << wide
            let top = ((box.top &- margins.1) >> tall) << tall
            self.factors = factors
            self.across = across
            self.down = down
            self.left = left
            self.top = top
            self.columns = (box.right &+ margins.0 &- left &+ factors.0 &- 1) >> wide
            self.rows = (box.bottom &+ margins.1 &- top &+ factors.1 &- 1) >> tall
        }

        private static func margin(_ spread: Picture.Renderer.CPU.Spread) -> Int { Int(Picture.Renderer.CPU.Box.held(spread.reach)) &+ 2 }
    }
#endif
