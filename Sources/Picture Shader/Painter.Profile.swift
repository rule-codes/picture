import Geometry
import Numeric
import Vector

extension Painter {
    struct Profile {
        let values: SIMD4<Float>
    }
}

extension Painter.Profile {
    @inline(always)
    func height(_ inward: Float) -> Float {
        Geometry<Float, Void>.Superellipse.height(inward, thickness: values.x, rim: values.y, exponent: values.z)
    }

    @inline(always)
    func normal(_ sample: Painter.Region.Sample) -> Vector<3, Float> {
        let slope = Geometry<Float, Void>.Superellipse.slope(-sample.distance, thickness: values.x, rim: values.y, exponent: values.z)
        return Geometry<Float, Void>.Superellipse.normal(slope: slope, sample.x, sample.y)
    }
}
