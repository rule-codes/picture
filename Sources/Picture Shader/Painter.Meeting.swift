import Matrix
import Numeric

extension Painter {
    /// What a ray meets.
    struct Meeting {
        /// The distance, and the normal.
        let values: SIMD4<Float>
        let triangle: Int32
    }
}
