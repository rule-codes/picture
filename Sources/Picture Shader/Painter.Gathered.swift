import Matrix
import Numeric

extension Painter {
    /// What the rays of one trace add up to.
    struct Gathered {
        var sum = SIMD4<Float>.zero
        var mirror = SIMD4<Float>.zero
        var direction = Vector<3, Float>.zero
        var place = Point<2, Float>(x: 0, y: 0)
        var total: Float = 0
        var strongest: Float = 0
        var weight: Float = 0
        var portion: Float = 0
        var coat: Float = 0
        var depth: Int32 = 0
        var leaves: Int32 = 0
        var seen = false
    }
}

extension Painter.Gathered {
    @inline(always)
    var pixel: Painter.Pixel { Painter.held(total > 0 ? sum / SIMD4(repeating: total) : sum) }
}
