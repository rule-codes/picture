extension Shader {
    /// Every pixel of a sheet put into a texture of the sheet's size.
    package struct Raise: Shader.Kernel {
        let source: Shader.Sheet
        let target: Shader.Texture

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            source = Shader.Sheet(arguments[0], Shader.Box(arguments[1][0]))
            target = arguments.texture(0)
        }
    }
}

extension Shader.Raise {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = source.box.pixel(place) else { return }
        target.write(source[within: x, y].vector, at: place)
    }
}
