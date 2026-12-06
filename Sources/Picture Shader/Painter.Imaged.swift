extension Painter {
    /// An image's part put over the canvas by a coverage read from a texture of windings.
    package struct Imaged: Shader.Kernel {
        let pictured: Painter.Pictured
        let winding: Painter.Winding

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            pictured = Painter.Pictured(arguments)
            winding = Painter.Winding(arguments.texture(0), arguments[11][0], arguments[12][0])
        }
    }
}

extension Painter.Imaged {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = pictured.part.coverage.box.pixel(place) else { return }
        pictured.put(winding.share(at: place), x, y)
    }
}
