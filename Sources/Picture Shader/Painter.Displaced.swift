import Matrix

extension Painter {
    /// A layer's sheet displaced and put onto the canvas in one pass, as `Displacing` and then `Composite` would.
    package struct Displaced: Shader.Kernel {
        let canvas: Painter.Canvas
        let visit: Painter.Box
        let sheet: Painter.Sheet
        let mode: Painter.Mode
        let shown: Painter.Box
        let displacement: Painter.Displacement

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
            shown = Painter.Box(arguments[9][0])
            displacement = Painter.Displacement(
                back: Matrix<2, 3, Float>(arguments[10][0], arguments[11][0]),
                forth: Matrix<2, 3, Float>(arguments[12][0], arguments[13][0]),
                field: arguments[14][0],
                seeds: arguments[15][0],
                tables: (arguments[16], arguments[17]),
                origins: arguments[18],
                sizes: arguments[19]
            )
        }
    }
}

extension Painter.Displaced {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = visit.pixel(place) else { return }
        var pixel = Painter.Pixel.transparent
        if shown.contains(x, y) {
            let read = displacement.place(x, y)
            pixel = sheet.sample(read[0], read[1])
        }
        canvas.put(pixel, x, y, mode)
    }
}
