import Matrix

extension Painter {
    /// A layer's sheet put onto the canvas.
    package struct Composite: Shader.Kernel {
        let canvas: Painter.Canvas
        let visit: Painter.Box
        let sheet: Painter.Sheet
        let mode: Painter.Mode

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            let modes: SIMD4<Int32> = arguments[7][0]
            canvas = Painter.Canvas(
                Painter.Sheet(arguments[0], Painter.Box(arguments[1][0])),
                clip: Painter.Coverage(arguments[5], Painter.Box(arguments[6][0])),
                modes.z != 0
            )
            visit = Painter.Box(arguments[2][0])
            sheet = Painter.Sheet(arguments[3], Painter.Box(arguments[4][0]))
            mode = Painter.Mode(modes.x, modes.y, arguments[8][0])
        }
    }
}

extension Painter.Composite {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = visit.pixel(place) else { return }
        canvas.put(sheet[x, y], x, y, mode)
    }
}
