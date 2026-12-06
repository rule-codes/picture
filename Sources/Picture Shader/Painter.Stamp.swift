import Matrix

extension Painter {
    /// A layer holding one solid fill and no effects, put onto the canvas without a sheet: each pixel is the fill
    /// over transparent by its coverage, composited as the layer's sheet would be.
    package struct Stamp: Shader.Kernel {
        let canvas: Painter.Canvas
        let visit: Painter.Box
        let coverage: Painter.Coverage
        let color: Painter.Pixel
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
            coverage = Painter.Coverage(arguments[3], Painter.Box(arguments[4][0]))
            color = Painter.Pixel(arguments[5][0] as SIMD4<Float>)
            mode = Painter.Mode(modes.x, modes.y, arguments[9][0])
        }
    }
}

extension Painter.Stamp {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = visit.pixel(place) else { return }
        let covered = coverage[x, y]
        canvas.put(covered > 0 ? color.composited(over: .transparent, coverage: covered) : .transparent, x, y, mode)
    }
}
