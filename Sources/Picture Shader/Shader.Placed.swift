import Matrix

extension Shader {
    /// A layer holding only an image's part put onto the canvas in one pass, as painting the part on the layer's
    /// sheet and then putting the sheet down would.
    package struct Placed: Shader.Kernel {
        let canvas: Shader.Canvas
        let visit: Shader.Box
        let part: Shader.Part
        let mode: Shader.Mode

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            let modes: SIMD4<Int32> = arguments[8][0]
            canvas = Shader.Canvas(
                Shader.Sheet(arguments[0], Shader.Box(arguments[1][0])),
                clip: Shader.Coverage(arguments[6], Shader.Box(arguments[7][0])),
                modes.z != 0
            )
            visit = Shader.Box(arguments[2][0])
            part = Shader.Part(
                coverage: Shader.Coverage(arguments[3], Shader.Box(arguments[4][0])),
                sheet: Shader.Sheet(arguments[5], Shader.Box(arguments[10][0])),
                map: Matrix<2, 3, Float>(arguments[11][0], arguments[12][0])
            )
            mode = Shader.Mode(modes.x, modes.y, arguments[9][0])
        }
    }
}

extension Shader.Placed {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = visit.pixel(place) else { return }
        canvas.put(part.put(over: .transparent, x, y), x, y, mode)
    }
}
