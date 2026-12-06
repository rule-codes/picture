import Matrix

extension Painter {
    /// An image's part put over the canvas by its coverage.
    package struct Pictured: Shader.Kernel {
        let canvas: Painter.Canvas
        let part: Painter.Part

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            let masks: Int32 = arguments[6][0]
            canvas = Painter.Canvas(
                Painter.Sheet(arguments[0], Painter.Box(arguments[1][0])),
                clip: Painter.Coverage(arguments[4], Painter.Box(arguments[5][0])),
                masks != 0
            )
            part = Painter.Part(
                coverage: Painter.Coverage(arguments[3], Painter.Box(arguments[2][0])),
                sheet: Painter.Sheet(arguments[7], Painter.Box(arguments[8][0])),
                map: Matrix<2, 3, Float>(arguments[9][0], arguments[10][0])
            )
        }
    }
}

extension Painter.Pictured {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = part.coverage.box.pixel(place) else { return }
        put(part.coverage.values[part.coverage.box.index(x, y)], x, y)
    }

    /// Puts the part over a pixel of the canvas by its coverage there.
    @inline(always)
    func put(_ covered: Float, _ x: Int32, _ y: Int32) {
        guard covered > 0 else { return }
        let source = part.source(x, y)
        canvas.update(x, y) { source.composited(over: $0, coverage: covered) }
    }
}
