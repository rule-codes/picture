import Numeric
import Raster

extension Painter {
    /// How far up or down the nearest point inside and the nearest outside are, up to a reach, or -1.
    package struct Columns: Shader.Kernel {
        let inner: Shader.Buffer<UInt8>
        let target: Shader.Buffer<SIMD2<Int16>>
        /// The columns, the rows and the reach.
        let shape: SIMD4<Int32>

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            inner = arguments[0]
            target = arguments[1]
            shape = arguments[2][0]
        }
    }
}

extension Painter.Columns {
    @inline(always)
    package func run(at place: Shader.Place) {
        let x = Int32(bitPattern: place.column)
        let y = Int32(bitPattern: place.row)
        guard x < shape.x, y < shape.y else { return }
        let (within, without) = Raster<Float>.steps(
            row: Ordinal(UInt(Int(y))),
            rows: Cardinal(UInt(Int(shape.y))),
            reach: Cardinal(UInt(Int(shape.z))),
            inside: { row in
                inner[Int32(truncatingIfNeeded: row) &* shape.x &+ x] != 0
            }
        )
        target[y &* shape.x &+ x] = SIMD2(Int16(truncatingIfNeeded: within), Int16(truncatingIfNeeded: without))
    }
}
