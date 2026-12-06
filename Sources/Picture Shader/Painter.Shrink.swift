extension Painter {
    /// The mean of each block of a sheet, transparent beyond its box, on a grid whose first block begins at an origin.
    package struct Shrink: Shader.Kernel {
        let sheet: Painter.Sheet
        let reduced: Shader.Buffer<SIMD4<Float16>>
        /// The origin, and the grid's columns and rows.
        let grid: SIMD4<Int32>
        let factor: SIMD2<Int32>

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            sheet = Painter.Sheet(arguments[0], Painter.Box(arguments[1][0]))
            reduced = arguments[2]
            grid = arguments[3][0]
            factor = arguments[4][0]
        }
    }
}

extension Painter.Shrink {
    @inline(always)
    package func run(at place: Shader.Place) {
        let column = Int32(bitPattern: place.column)
        let row = Int32(bitPattern: place.row)
        guard column < grid.z, row < grid.w else { return }
        let left = grid.x &+ column &* factor.x
        let top = grid.y &+ row &* factor.y
        var total = SIMD4<Float>.zero
        var y = top
        while y < top &+ factor.y {
            var x = left
            while x < left &+ factor.x {
                if sheet.box.contains(x, y) { total += sheet[within: x, y].vector }
                x &+= 1
            }
            y &+= 1
        }
        reduced[row &* grid.z &+ column] = SIMD4<Float16>(total / SIMD4(repeating: Float(factor.x &* factor.y)))
    }
}
