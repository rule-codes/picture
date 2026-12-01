import Numeric
import Raster

extension Shader {
    /// The picture behind a glass over a frost's grid: blocks averaged, the nearest pixel beyond its edge.
    package struct Frosted: Shader.Kernel {
        let before: Shader.Sheet
        let target: Shader.Buffer<SIMD4<Float16>>
        /// The grid's box, and its columns, rows and how many pixels a block is across.
        let box: SIMD4<Int32>
        let size: SIMD4<Int32>

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            before = Shader.Sheet(arguments[0], Shader.Box(arguments[1][0]))
            target = arguments[2]
            let level: Shader.Buffer<SIMD4<Int32>> = arguments[3]
            box = level[0]
            size = level[2]
        }
    }
}

extension Shader.Frosted {
    @inline(always)
    package func run(at place: Shader.Place) {
        let column = Int32(bitPattern: place.column)
        let row = Int32(bitPattern: place.row)
        guard column < size.x, row < size.y else { return }
        let factor = size.z
        var sum = SIMD4<Float>.zero
        var dy: Int32 = 0
        while dy < factor {
            var dx: Int32 = 0
            while dx < factor {
                let x = Swift.min(Swift.max(box.x &+ column &* factor &+ dx, before.box.left), before.box.right &- 1)
                let y = Swift.min(Swift.max(box.y &+ row &* factor &+ dy, before.box.top), before.box.bottom &- 1)
                sum += before[within: x, y].vector
                dx &+= 1
            }
            dy &+= 1
        }
        target[row &* size.x &+ column] = SIMD4<Float16>(sum / SIMD4(repeating: Float(factor &* factor)))
    }
}
