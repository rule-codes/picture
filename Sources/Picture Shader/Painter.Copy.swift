import Matrix

extension Painter {
    /// Every pixel of a box read from a sheet.
    package struct Copy: Shader.Kernel {
        let target: Painter.Sheet
        let source: Painter.Sheet

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            target = Painter.Sheet(arguments[0], Painter.Box(arguments[1][0]))
            source = Painter.Sheet(arguments[2], Painter.Box(arguments[3][0]))
        }
    }
}

extension Painter.Copy {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = target.box.pixel(place) else { return }
        target[within: x, y] = source[x, y]
    }
}
