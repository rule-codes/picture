extension Shader {
    /// Every pixel of a sheet read from a texture of the sheet's size.
    package struct Lower: Shader.Kernel {
        let target: Shader.Sheet
        let source: Shader.Texture

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            target = Shader.Sheet(arguments[0], Shader.Box(arguments[1][0]))
            source = arguments.texture(0)
        }
    }
}

extension Shader.Lower {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = target.box.pixel(place) else { return }
        target[within: x, y] = Shader.Pixel(source.read(at: place))
    }
}
