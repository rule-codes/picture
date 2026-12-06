import Matrix

extension Painter {
    /// A sheet displaced.
    package struct Displacing: Shader.Kernel {
        let target: Painter.Sheet
        let sheet: Painter.Sheet
        let displacement: Painter.Displacement

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            sheet = Painter.Sheet(arguments[0], Painter.Box(arguments[1][0]))
            target = Painter.Sheet(arguments[2], Painter.Box(arguments[3][0]))
            displacement = Painter.Displacement(
                back: Matrix<2, 3, Float>(arguments[4][0], arguments[5][0]),
                forth: Matrix<2, 3, Float>(arguments[6][0], arguments[7][0]),
                field: arguments[8][0],
                seeds: arguments[9][0],
                tables: (arguments[10], arguments[11]),
                origins: arguments[12],
                sizes: arguments[13]
            )
        }
    }
}

extension Painter.Displacing {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = target.box.pixel(place) else { return }
        let read = displacement.place(x, y)
        target[within: x, y] = sheet.sample(read[0], read[1])
    }
}
