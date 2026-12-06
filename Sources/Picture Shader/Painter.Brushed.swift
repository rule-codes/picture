extension Painter {
    /// A paint put over the canvas by a coverage read from a texture of windings.
    package struct Brushed: Shader.Kernel {
        let paint: Painter.Paint
        let winding: Painter.Winding

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            paint = Painter.Paint(arguments)
            winding = Painter.Winding(arguments.texture(0), arguments[12][0], arguments[13][0])
        }
    }
}

extension Painter.Brushed {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = paint.area.pixel(place) else { return }
        paint.put(winding.share(at: place), x, y)
    }
}
