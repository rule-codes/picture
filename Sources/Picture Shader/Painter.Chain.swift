extension Painter {
    /// One pass of a blur along an axis over a frame of raster space: each pixel the running interpolation of its
    /// taps, read from a source, transparent beyond it.
    package struct Chain: Shader.Kernel {
        let source: Painter.Sheet
        let target: Shader.Buffer<SIMD4<Float16>>
        /// The frame's columns and rows, whether the taps lie down, and how many there are.
        let shape: SIMD4<Int32>
        let offsets: Shader.Buffer<Int32>
        let parameters: Shader.Buffer<Float>
        let frame: Painter.Box

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            source = Painter.Sheet(arguments[0], Painter.Box(arguments[6][0]))
            target = arguments[1]
            shape = arguments[2][0]
            offsets = arguments[3]
            parameters = arguments[4]
            frame = Painter.Box(arguments[5][0])
        }
    }
}

extension Painter.Chain {
    @inline(always)
    package func run(at place: Shader.Place) {
        let x = Int32(bitPattern: place.column)
        let y = Int32(bitPattern: place.row)
        guard x < shape.x, y < shape.y else { return }
        var result = Painter.Pixel.transparent
        var tap: Int32 = 0
        while tap < shape.w {
            let offset = offsets[tap]
            let column = shape.z != 0 ? x : x &+ offset
            let row = shape.z != 0 ? y &+ offset : y
            let pixel = source[frame.left &+ column, frame.top &+ row]
            result = tap == 0 ? pixel : result.interpolated(to: pixel, at: parameters[tap])
            tap &+= 1
        }
        target[y &* shape.x &+ x] = result.half
    }
}

extension W3C.Compositing.Premultiplied where Scalar == Float {
    /// The share of the light that lies above a level, from which it grows along a knee.
    func above(_ level: Float, knee: Float) -> Self {
        let brightness = Swift.max(color.red, Swift.max(color.green, color.blue))
        guard brightness > 0 else { return .transparent }
        let above = brightness - level
        let kept: Float
        if !(above > 0) {
            kept = 0
        } else if !(knee > 0) || !(above < knee) {
            kept = above - Swift.max(knee, 0) / 2
        } else {
            kept = above * above / (2 * knee)
        }
        let portion = Swift.min(kept / brightness, 1)
        return portion > 0 ? Self(color: color.map { $0 * portion }, alpha: alpha * portion) : .transparent
    }
}
