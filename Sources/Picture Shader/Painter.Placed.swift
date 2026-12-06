import Matrix

extension Painter {
    /// A layer holding only an image's part put onto the canvas in one pass, as painting the part on the layer's
    /// sheet and then putting the sheet down would.
    package struct Placed: Shader.Kernel {
        let canvas: Painter.Canvas
        let visit: Painter.Box
        let part: Painter.Part
        let mode: Painter.Mode

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            let modes: SIMD4<Int32> = arguments[8][0]
            canvas = Painter.Canvas(
                Painter.Sheet(arguments[0], Painter.Box(arguments[1][0])),
                clip: Painter.Coverage(arguments[6], Painter.Box(arguments[7][0])),
                modes.z != 0
            )
            visit = Painter.Box(arguments[2][0])
            part = Painter.Part(
                coverage: Painter.Coverage(arguments[3], Painter.Box(arguments[4][0])),
                sheet: Painter.Sheet(arguments[5], Painter.Box(arguments[10][0])),
                map: Matrix<2, 3, Float>(arguments[11][0], arguments[12][0])
            )
            mode = Painter.Mode(modes.x, modes.y, arguments[9][0])
        }
    }
}

extension Painter.Placed {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = visit.pixel(place) else { return }
        canvas.put(part.put(over: .transparent, x, y), x, y, mode)
    }
}
