import Geometry
import Numeric
import Vector

extension Painter.Region {
    /// A signed distance to a boundary, and its gradient.
    struct Sample {
        var distance: Float
        var x: Float
        var y: Float

        @inline(always)
        init(_ distance: Float, _ x: Float, _ y: Float) {
            self.distance = distance
            self.x = x
            self.y = y
        }

        @inline(always)
        init(_ vector: SIMD4<Float>) { self.init(vector.x, vector.y, vector.z) }

        @inline(always)
        init(_ law: Geometry<Float, Void>.Region.Sample) { self.init(law.distance, law.gradient[0], law.gradient[1]) }
    }
}

extension Painter.Region.Sample {
    @inline(always)
    var vector: SIMD4<Float> { SIMD4(distance, x, y, 0) }

    @inline(always)
    var law: Geometry<Float, Void>.Region.Sample { Geometry<Float, Void>.Region.Sample(distance: distance, gradient: Vector([x, y])) }
}
