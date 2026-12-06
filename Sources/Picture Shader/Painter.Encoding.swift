extension Painter {
    /// Every pixel of a sheet that is a texture, encoded as `Painter.Encode` encodes a sheet on the heap: a word a
    /// pixel, row after row. The sheet's pixels are not put on the heap first.
    package struct Encoding: Shader.Kernel {
        let source: Shader.Texture
        let target: Shader.Buffer<UInt32>
        let levels: Painter.Levels
        let size: SIMD2<Int32>

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            source = arguments.texture(0)
            target = arguments[0]
            levels = Painter.Levels(bounds: arguments[1])
            size = arguments[2][0]
        }
    }
}

extension Painter.Encoding {
    @inline(always)
    package func run(at place: Shader.Place) {
        let column = Int32(bitPattern: place.column)
        let row = Int32(bitPattern: place.row)
        guard column < size.x, row < size.y else { return }
        let bgra = levels.encoded(Painter.Pixel(source.read(at: place)))
        target[row &* size.x &+ column] = bgra.x | bgra.y &<< 8 | bgra.z &<< 16 | bgra.w &<< 24
    }
}
