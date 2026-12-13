extension Painter {
    package struct Threshold: Shader.Kernel {
        let sheet: Shader.Buffer<SIMD4<Float16>>
        let count: Int32
        let level: SIMD2<Float>

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            sheet = arguments[0]
            count = arguments[1][0]
            level = arguments[2][0]
        }
    }
}

extension Painter.Threshold {
    @inline(always)
    package func run(at place: Shader.Place) {
        let index = Int32(bitPattern: place.column)
        guard index < count else { return }
        sheet[index] = Painter.Pixel(sheet[index]).above(level.x, knee: level.y).half
    }
}
