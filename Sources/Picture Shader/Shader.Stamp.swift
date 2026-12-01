import Matrix

extension Shader {
    /// A layer holding one solid fill and no effects, put onto the canvas without a sheet: each pixel is the fill
    /// over transparent by its coverage, composited as the layer's sheet would be.
    package struct Stamp: Shader.Kernel {
        let canvas: Shader.Canvas
        let visit: Shader.Box
        let coverage: Shader.Coverage
        let color: Shader.Pixel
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
            coverage = Shader.Coverage(arguments[3], Shader.Box(arguments[4][0]))
            color = Shader.Pixel(arguments[5][0] as SIMD4<Float>)
            mode = Shader.Mode(modes.x, modes.y, arguments[9][0])
        }
    }
}

extension Shader.Stamp {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = visit.pixel(place) else { return }
        let covered = coverage[x, y]
        canvas.put(covered > 0 ? color.composited(over: .transparent, coverage: covered) : .transparent, x, y, mode)
    }
}
