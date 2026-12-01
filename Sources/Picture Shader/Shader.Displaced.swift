import Matrix

extension Shader {
    /// A layer's sheet displaced and put onto the canvas in one pass, as `Displacing` and then `Composite` would.
    package struct Displaced: Shader.Kernel {
        let canvas: Shader.Canvas
        let visit: Shader.Box
        let sheet: Shader.Sheet
        let mode: Shader.Mode
        let shown: Shader.Box
        let displacement: Shader.Displacement

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            let modes: SIMD4<Int32> = arguments[7][0]
            canvas = Shader.Canvas(
                Shader.Sheet(arguments[0], Shader.Box(arguments[1][0])),
                clip: Shader.Coverage(arguments[5], Shader.Box(arguments[6][0])),
                modes.z != 0
            )
            visit = Shader.Box(arguments[2][0])
            sheet = Shader.Sheet(arguments[3], Shader.Box(arguments[4][0]))
            mode = Shader.Mode(modes.x, modes.y, arguments[8][0])
            shown = Shader.Box(arguments[9][0])
            displacement = Shader.Displacement(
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

extension Shader.Displaced {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = visit.pixel(place) else { return }
        var pixel = Shader.Pixel.transparent
        if shown.contains(x, y) {
            let read = displacement.place(x, y)
            pixel = sheet.sample(read[0], read[1])
        }
        canvas.put(pixel, x, y, mode)
    }
}
