import Matrix
import Numeric

extension Painter {
    /// Where a pane lies: the map from the area's pixels to its plane, its profile, and its region's steps.
    struct Laid {
        let map: Matrix<2, 3, Float>
        let pane: Painter.Pane

        @inline(always)
        init(_ arguments: Shader.Arguments, region: Int32, _ buffer: Int32) {
            let words: Shader.Buffer<SIMD4<Float>> = arguments[buffer]
            let whole: Shader.Buffer<SIMD4<Int32>> = arguments[buffer]
            map = Matrix<2, 3, Float>(words[0], words[1])
            pane = Painter.Pane(region: Painter.Region(values: arguments[region], steps: whole[3].x), profile: Painter.Profile(values: words[2]))
        }
    }
}
