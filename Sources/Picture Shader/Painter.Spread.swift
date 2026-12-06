extension Painter {
    /// One pass of a blur along an axis from a sheet that is a texture into one that is: at each pixel of the
    /// target what `Painter.Chain` works out, the running interpolation of its taps, transparent beyond the source.
    /// Neither sheet's pixels are read from or written to the heap.
    package struct Spread: Shader.Fragment {
        let source: Shader.Texture
        let frame: Painter.Box
        let box: Painter.Box
        /// Whether the taps lie down, in `z`, and how many there are, in `w`.
        let shape: SIMD4<Int32>
        let offsets: Shader.Buffer<Int32>
        let parameters: Shader.Buffer<Float>

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            source = arguments.texture(0)
            frame = Painter.Box(arguments[0][0])
            box = Painter.Box(arguments[1][0])
            shape = arguments[2][0]
            offsets = arguments[3]
            parameters = arguments[4]
        }
    }
}

extension Painter.Spread {
    @inline(always)
    package func run(at point: SIMD2<Float>, _ handed: Shader.Handed) -> SIMD4<Float> {
        let x = frame.left &+ Int32(point.x.rounded(.down))
        let y = frame.top &+ Int32(point.y.rounded(.down))
        var result = Painter.Pixel.transparent
        var tap: Int32 = 0
        while tap < shape.w {
            let offset = offsets[tap]
            let column = shape.z != 0 ? x : x &+ offset
            let row = shape.z != 0 ? y &+ offset : y
            var pixel = Painter.Pixel.transparent
            if box.contains(column, row) {
                pixel = Painter.Pixel(source.read(at: Shader.Place(column: UInt32(bitPattern: column &- box.left), row: UInt32(bitPattern: row &- box.top))))
            }
            result = tap == 0 ? pixel : result.interpolated(to: pixel, at: parameters[tap])
            tap &+= 1
        }
        return result.vector
    }
}
