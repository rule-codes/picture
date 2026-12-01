import Matrix

extension Shader {
    /// A layer's sheet put onto the canvas.
    package struct Composite: Shader.Kernel {
        let canvas: Shader.Canvas
        let visit: Shader.Box
        let sheet: Shader.Sheet
        let mode: Shader.Mode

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
        }
    }
}

extension Shader.Composite {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = visit.pixel(place) else { return }
        canvas.put(sheet[x, y], x, y, mode)
    }
}
