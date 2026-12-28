import Attenuation
import Numeric
import Raster

extension Painter {
    package struct Stage {
        private let whole: Shader.Buffer<SIMD4<Int32>>
        private let words: Shader.Buffer<SIMD4<Float>>

        @inline(always)
        init(_ arguments: Shader.Arguments, _ buffer: Int32) {
            whole = arguments[buffer]
            words = arguments[buffer]
        }
    }
}

extension Painter.Stage {
    @inline(always)
    var canvasBox: Painter.Box { Painter.Box(whole[0]) }
    @inline(always)
    var area: Painter.Box { Painter.Box(whole[1]) }
    @inline(always)
    var maskBox: Painter.Box { Painter.Box(whole[2]) }
    @inline(always)
    var beforeBox: Painter.Box { Painter.Box(whole[3]) }
    @inline(always)
    var counts: SIMD4<Int32> { whole[4] }
    @inline(always)
    var depth: SIMD4<Float> { words[5] }
    @inline(always)
    var haze: Painter.Pixel { Painter.Pixel(words[6]) }
    @inline(always)
    var linear: SIMD4<Float> { words[7] }
    @inline(always)
    var floor: SIMD4<Float> { words[8] }
    @inline(always)
    var horizon: SIMD4<Float> { words[9] }
    @inline(always)
    var ceiling: SIMD4<Float> { words[10] }

    @inline(always)
    func canvas(_ arguments: Shader.Arguments, _ buffer: Int32, clip: Int32) -> Painter.Canvas {
        Painter.Canvas(
            Painter.Sheet(arguments[buffer], canvasBox),
            clip: Painter.Coverage(arguments[clip], maskBox),
            counts.w != 0
        )
    }

    @inline(always)
    func tile(_ x: Int32, _ y: Int32) -> Int32 {
        let side = Swift.max(counts.y, 1)
        return (y &- area.top) / side &* counts.z &+ (x &- area.left) / side
    }

    @inline(always)
    func hazed(_ color: Painter.Pixel, depth at: Float) -> Painter.Pixel {
        let depth = depth
        guard depth.y > 0 else { return color }
        let far = depth.w != 0 ? (at == 0 ? Float.infinity : depth.z / at) : at * depth.z
        guard far > 0 else { return color }
        return color.interpolated(to: haze, at: Attenuation.absorbed(density: depth.y, over: far))
    }
}
