import Matrix

extension Painter {
    package struct Paint: Shader.Kernel {
        let canvas: Painter.Canvas
        let area: Painter.Box
        let coverage: Shader.Buffer<Float>
        let kind: Int32
        let color: SIMD4<Float>
        let gradient: SIMD4<Float>
        let stops: Painter.Stops

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            let kinds: SIMD4<Int32> = arguments[6][0]
            canvas = Painter.Canvas(
                Painter.Sheet(arguments[0], Painter.Box(arguments[1][0])),
                clip: Painter.Coverage(arguments[4], Painter.Box(arguments[5][0])),
                kinds.y != 0
            )
            area = Painter.Box(arguments[2][0])
            coverage = arguments[3]
            kind = kinds.x
            color = arguments[7][0]
            gradient = arguments[8][0]
            stops = Painter.Stops(bounds: arguments[9], reciprocals: arguments[10], pixels: arguments[11], start: 0, count: kinds.z)
        }
    }
}

extension Painter.Paint {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = area.pixel(place) else { return }
        put(coverage[area.index(x, y)], x, y)
    }

    @inline(always)
    func put(_ covered: Float, _ x: Int32, _ y: Int32) {
        guard covered > 0 else { return }
        let source = source(x, y)
        canvas.update(x, y) { source.composited(over: $0, coverage: covered) }
    }

    @inline(always)
    func source(_ x: Int32, _ y: Int32) -> Painter.Pixel {
        guard kind != 0 else { return Painter.Pixel(color) }
        let point = Matrix<2, 3, Float>(color, gradient).centre(x, y)
        return stops.pixel(at: kind == 1 ? point[1] : (point[0] * point[0] + point[1] * point[1]).squareRoot())
    }
}
