import Geometry
import Numeric
import Vector

extension Painter {
    /// A pane's profile: its thickness, its rim, the exponent of its edge and how many pixels its unit is.
    struct Profile {
        let values: SIMD4<Float>
    }
}

extension Painter.Profile {
    /// How high the glass stands a distance in from its boundary, by `Geometry.Superellipse.height`.
    @inline(always)
    func height(_ inward: Float) -> Float {
        Geometry<Float, Void>.Superellipse.height(inward, thickness: values.x, rim: values.y, exponent: values.z)
    }

    /// The surface's normal where a region has a sample, by `Geometry.Superellipse.normal`.
    @inline(always)
    func normal(_ sample: Painter.Region.Sample) -> Vector<3, Float> {
        let slope = Geometry<Float, Void>.Superellipse.slope(-sample.distance, thickness: values.x, rim: values.y, exponent: values.z)
        return Geometry<Float, Void>.Superellipse.normal(slope: slope, sample.x, sample.y)
    }
}
