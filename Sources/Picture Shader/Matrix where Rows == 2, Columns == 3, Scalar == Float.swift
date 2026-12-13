import Matrix
import Vector

extension Matrix where Rows == 2, Columns == 3, Scalar == Float {
    @inline(always)
    init(_ across: SIMD4<Float>, _ down: SIMD4<Float>) {
        self.init(rows: [[across.x, across.y, across.z], [down.x, down.y, down.z]])
    }

    @inline(always)
    func callAsFunction(_ x: Float, _ y: Float) -> Point<2, Float> {
        let moved = applied(to: Vector([x, y]))
        return Point(x: moved[0], y: moved[1])
    }

    @inline(always)
    func centre(_ x: Int32, _ y: Int32) -> Point<2, Float> {
        self(Float(x) + 0.5, Float(y) + 0.5)
    }
}
