extension Painter {
    /// Every pixel of a sheet read from a texture of the sheet's size.
    package struct Lower: Shader.Kernel {
        let target: Painter.Sheet
        let source: Shader.Texture

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            target = Painter.Sheet(arguments[0], Painter.Box(arguments[1][0]))
            source = arguments.texture(0)
        }
    }
}

extension Painter.Lower {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = target.box.pixel(place) else { return }
        target[within: x, y] = Painter.Pixel(source.read(at: place))
    }
}
