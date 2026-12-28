import Numeric
import Raster

extension Painter {
    package struct Columns: Shader.Kernel {
        let inner: Shader.Buffer<UInt8>
        let target: Shader.Buffer<SIMD2<Int16>>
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
        guard x >= 0, y >= 0, x < shape.x, y < shape.y else { return }
        let (within, without) = Raster<Float>.steps(
            row: Ordinal(UInt(place.row)),
            rows: Cardinal(UInt(clamping: Int(shape.y))),
            reach: Cardinal(UInt(clamping: Int(shape.z))),
            inside: { row in
                inner[Int32(truncatingIfNeeded: row) &* shape.x &+ x] != 0
            }
        )
        target[y &* shape.x &+ x] = SIMD2(Int16(truncatingIfNeeded: within), Int16(truncatingIfNeeded: without))
    }
}
