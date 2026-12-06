extension Painter {
    /// A canvas's pixels encoded and written into a texture: each level over 255, which the texture's conversion to
    /// 8 bits gives back exactly.
    package struct Present: Shader.Kernel {
        let canvas: Shader.Buffer<SIMD4<Float16>>
        let levels: Painter.Levels
        let size: SIMD2<Int32>
        let surface: Shader.Surface

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            canvas = arguments[0]
            levels = Painter.Levels(bounds: arguments[1])
            size = arguments[2][0]
            #if SHADER
                surface = Shader.Surface()
            #else
                surface = Shader.Surface(arguments[3], columns: size.x)
            #endif
        }
    }
}

extension Painter.Present {
    @inline(always)
    package func run(at place: Shader.Place) {
        let column = Int32(bitPattern: place.column)
        let row = Int32(bitPattern: place.row)
        guard column < size.x, row < size.y else { return }
        let bgra = levels.encoded(Painter.Pixel(canvas[row &* size.x &+ column]))
        surface.write(SIMD4(Float(bgra.z), Float(bgra.y), Float(bgra.x), Float(bgra.w)) / SIMD4(repeating: 255), at: place)
    }
}
