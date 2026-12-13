import Numeric
import Raster

extension Painter {
    struct Cast {
        let values: SIMD4<Float>
    }
}

extension Painter.Cast {
    @inline(always)
    func portion(_ away: Float) -> Float {
        let soft: Float =
            values.y > 0 ? 1 / (1 + Shader.Math.exp(Swift.min(1.7 * away / values.y, 80))) : away <= 0 ? 1 : 0
        return soft * values.x
    }
}
