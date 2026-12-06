extension Painter {
    /// A canvas's pixels as encoded ones, blue, green, red and alpha.
    package struct Encode: Shader.Kernel {
        let canvas: Shader.Buffer<SIMD4<Float16>>
        let target: Shader.Buffer<UInt32>
        let levels: Painter.Levels
        let count: Int32

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            canvas = arguments[0]
            target = arguments[1]
            levels = Painter.Levels(bounds: arguments[2])
            count = arguments[3][0]
        }
    }
}

extension Painter.Encode {
    @inline(always)
    package func run(at place: Shader.Place) {
        let index = Int32(bitPattern: place.column)
        guard index < count else { return }
        let bgra = levels.encoded(Painter.Pixel(canvas[index]))
        target[index] = bgra.x | bgra.y &<< 8 | bgra.z &<< 16 | bgra.w &<< 24
    }
}
