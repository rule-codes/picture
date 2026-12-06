import Matrix

extension Painter {
    /// How far a displacement moves the place each pixel of a frame of raster space is read at, from the pixel's
    /// middle, across and down in the first two lanes. A renderer keeps the result in a texture, since it is the
    /// same for every picture that displaces the same frame the same way.
    package struct Drift: Shader.Fragment {
        let frame: Painter.Box
        let displacement: Painter.Displacement

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            frame = Painter.Box(arguments[0][0])
            displacement = Painter.Displacement(
                back: Matrix<2, 3, Float>(arguments[1][0], arguments[2][0]),
                forth: Matrix<2, 3, Float>(arguments[3][0], arguments[4][0]),
                field: arguments[5][0],
                seeds: arguments[6][0],
                tables: (arguments[7], arguments[8]),
                origins: arguments[9],
                sizes: arguments[10]
            )
        }
    }
}

extension Painter.Drift {
    @inline(always)
    package func run(at point: SIMD2<Float>, _ handed: Shader.Handed) -> SIMD4<Float> {
        let x = frame.left &+ Int32(point.x.rounded(.down))
        let y = frame.top &+ Int32(point.y.rounded(.down))
        let read = displacement.place(x, y)
        return SIMD4(read[0] - (Float(x) + 0.5), read[1] - (Float(y) + 0.5), 0, 0)
    }
}
