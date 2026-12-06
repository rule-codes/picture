extension Painter {
    /// Each pixel of a box read bilinearly from a reduced grid, at its centre, held to the grid's edge.
    package struct Grow: Shader.Kernel {
        let reduced: Shader.Buffer<SIMD4<Float16>>
        let grid: SIMD4<Int32>
        let factor: SIMD2<Int32>
        let target: Painter.Sheet

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            reduced = arguments[0]
            grid = arguments[1][0]
            factor = arguments[2][0]
            target = Painter.Sheet(arguments[3], Painter.Box(arguments[4][0]))
        }
    }
}

extension Painter.Grow {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = target.box.pixel(place) else { return }
        let u = Self.held((Float(x &- grid.x) + 0.5) / Float(factor.x) - 0.5, Float(grid.z &- 1))
        let v = Self.held((Float(y &- grid.y) + 0.5) / Float(factor.y) - 0.5, Float(grid.w &- 1))
        let left = Int32(u.rounded(.down))
        let top = Int32(v.rounded(.down))
        let right = Swift.min(left &+ 1, grid.z &- 1)
        let below = Swift.min(top &+ 1, grid.w &- 1)
        let across = u - Float(left)
        @inline(always)
        func line(_ row: Int32) -> Painter.Pixel {
            Painter.Pixel(reduced[row &* grid.z &+ left]).interpolated(to: Painter.Pixel(reduced[row &* grid.z &+ right]), at: across)
        }
        target[within: x, y] = line(top).interpolated(to: line(below), at: v - Float(top))
    }

    @inline(always)
    static func held(_ value: Float, _ most: Float) -> Float { Swift.min(Swift.max(value, 0), most) }
}
