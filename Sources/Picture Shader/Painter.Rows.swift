import Numeric
import Raster

extension Painter {
    /// The signed distance in pixels to the outline from what the columns found, up to a reach.
    package struct Rows: Shader.Kernel {
        let inner: Shader.Buffer<UInt8>
        let found: Shader.Buffer<SIMD2<Int16>>
        let target: Shader.Buffer<Float>
        let shape: SIMD4<Int32>

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            inner = arguments[0]
            found = arguments[1]
            target = arguments[2]
            shape = arguments[3][0]
        }
    }
}

extension Painter.Rows {
    @inline(always)
    package func run(at place: Shader.Place) {
        let x = Int32(bitPattern: place.column)
        let y = Int32(bitPattern: place.row)
        guard x < shape.x, y < shape.y else { return }
        let index = y &* shape.x &+ x
        let distance: Float = Raster<Float>.outline(
            column: Ordinal(UInt(Int(x))),
            columns: Cardinal(UInt(Int(shape.x))),
            reach: Cardinal(UInt(Int(shape.z))),
            coverage: inner[index] != 0 ? .covered : .uncovered,
            steps: { column in
                let pair = found[y &* shape.x &+ Int32(truncatingIfNeeded: column)]
                return (Int(pair.x), Int(pair.y))
            }
        )
        target[index] = distance / 2
    }
}
