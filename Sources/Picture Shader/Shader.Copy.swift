import Matrix

extension Shader {
    /// Every pixel of a box read from a sheet.
    package struct Copy: Shader.Kernel {
        let target: Shader.Sheet
        let source: Shader.Sheet

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            target = Shader.Sheet(arguments[0], Shader.Box(arguments[1][0]))
            source = Shader.Sheet(arguments[2], Shader.Box(arguments[3][0]))
        }
    }
}

extension Shader.Copy {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = target.box.pixel(place) else { return }
        target[within: x, y] = source[x, y]
    }
}
