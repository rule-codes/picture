extension Shader {
    /// A paint put over the canvas by a coverage read from a texture of windings.
    package struct Brushed: Shader.Kernel {
        let paint: Shader.Paint
        let winding: Shader.Winding

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            paint = Shader.Paint(arguments)
            winding = Shader.Winding(arguments.texture(0), arguments[12][0], arguments[13][0])
        }
    }
}

extension Shader.Brushed {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = paint.area.pixel(place) else { return }
        paint.put(winding.share(at: place), x, y)
    }
}
