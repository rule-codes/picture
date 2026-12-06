import Matrix

extension Painter {
    /// Every pixel set to one.
    package struct Flood: Shader.Kernel {
        let target: Shader.Buffer<SIMD4<Float16>>
        let pixel: SIMD4<Float>
        let count: Int32

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            target = arguments[0]
            pixel = arguments[1][0]
            count = arguments[2][0]
        }
    }
}

extension Painter.Flood {
    @inline(always)
    package func run(at place: Shader.Place) {
        let index = Int32(bitPattern: place.column)
        guard index < count else { return }
        target[index] = SIMD4<Float16>(pixel)
    }
}
