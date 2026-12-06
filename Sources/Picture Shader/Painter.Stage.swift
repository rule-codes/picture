import Attenuation
import Numeric
import Raster

extension Painter {
    /// What every kernel of a scene reads, laid out as the sender lays it out.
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
    /// The box of the picture as it stood before.
    @inline(always)
    var beforeBox: Painter.Box { Painter.Box(whole[3]) }
    /// Samples along a pixel's side, a tile's side, tiles in a row, and whether a clip limits.
    @inline(always)
    var counts: SIMD4<Int32> { whole[4] }
    /// The farthest depth, the haze's density, what takes a depth into a distance, and whether the view is in
    /// perspective.
    @inline(always)
    var depth: SIMD4<Float> { words[5] }
    @inline(always)
    var haze: Painter.Pixel { Painter.Pixel(words[6]) }
    @inline(always)
    var linear: SIMD4<Float> { words[7] }
    /// The studio's floor, and how wide its horizon's band is.
    @inline(always)
    var floor: SIMD4<Float> { words[8] }
    /// The studio's horizon, and how many lights it has.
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

    /// Which tile a pixel lies in.
    @inline(always)
    func tile(_ x: Int32, _ y: Int32) -> Int32 {
        (y &- area.top) / counts.y &* counts.z &+ (x &- area.left) / counts.y
    }

    /// A colour with the haze of its depth over it.
    @inline(always)
    func hazed(_ color: Painter.Pixel, depth at: Float) -> Painter.Pixel {
        let depth = depth
        guard depth.y > 0 else { return color }
        let far = depth.w != 0 ? (at == 0 ? Float.infinity : depth.z / at) : at * depth.z
        guard far > 0 else { return color }
        return color.interpolated(to: haze, at: Attenuation.absorbed(density: depth.y, over: far))
    }
}
