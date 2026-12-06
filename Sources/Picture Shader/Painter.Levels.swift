extension Painter {
    /// The least linear light of each sRGB level from 1 to 255, as `Pixel.BGRA` levels it.
    package struct Levels {
        let bounds: Shader.Buffer<Float>
    }
}

extension Painter.Levels {
    func level(_ linear: Float) -> UInt32 {
        guard linear >= bounds[0] else { return 0 }
        var low: Int32 = 0
        var high: Int32 = 255
        while high &- low > 1 {
            let middle = (low &+ high) / 2
            if linear >= bounds[middle] { low = middle } else { high = middle }
        }
        return UInt32(bitPattern: linear >= bounds[low] ? low &+ 1 : low)
    }

    /// Blue, green, red and alpha as `Pixel.BGRA` makes them: alpha held to 0 to 1 and rounded to a level,
    /// each colour divided by alpha and given its sRGB level, then multiplied by alpha's level over 255, rounded
    /// halves up.
    @inline(always)
    func encoded(_ pixel: Painter.Pixel) -> SIMD4<UInt32> {
        let alpha = pixel.alpha > 0 ? Swift.min(pixel.alpha, 1) : 0
        let cover = UInt32((alpha * 255 + 0.5).rounded(.down))
        @inline(always)
        func scaled(_ component: Float) -> UInt32 {
            alpha > 0 ? (level(component / alpha) &* cover &* 2 &+ 255) / 510 : 255 / 510
        }
        return SIMD4(scaled(pixel.color.blue), scaled(pixel.color.green), scaled(pixel.color.red), cover)
    }
}
