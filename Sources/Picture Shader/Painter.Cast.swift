import Numeric
import Raster

extension Painter {
    /// A shadow: how strong, how soft, and its offset.
    struct Cast {
        let values: SIMD4<Float>
    }
}

extension Painter.Cast {
    /// The share of it that falls at a signed distance from what casts it.
    @inline(always)
    func portion(_ away: Float) -> Float {
        let soft: Float =
            values.y > 0 ? 1 / (1 + Shader.Math.exp(Swift.min(1.7 * away / values.y, 80))) : away <= 0 ? 1 : 0
        return soft * values.x
    }
}
