import Matrix

extension Painter {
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
        let x = frame.left &+ Painter.whole(point.x.rounded(.down))
        let y = frame.top &+ Painter.whole(point.y.rounded(.down))
        let read = displacement.place(x, y)
        return SIMD4(read[0] - (Float(x) + 0.5), read[1] - (Float(y) + 0.5), 0, 0)
    }
}
