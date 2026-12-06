import Numeric
import Raster

extension Painter {
    /// A glass's shadow over the canvas, from the distances to its outline.
    package struct Shadowed: Shader.Kernel {
        let stage: Painter.Stage
        let canvas: Painter.Canvas
        let distances: Shader.Buffer<Float>
        let box: Painter.Box
        let color: Painter.Pixel
        let cast: Cast

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            stage = Painter.Stage(arguments, 1)
            canvas = stage.canvas(arguments, 0, clip: 6)
            distances = arguments[2]
            box = Painter.Box(arguments[3][0])
            color = Painter.Pixel(arguments[4][0] as SIMD4<Float>)
            cast = Cast(values: arguments[5][0])
        }
    }
}

extension Painter.Shadowed {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = box.pixel(place) else { return }
        let width = box.columns &* 2
        let height = box.rows &* 2
        let across = (Float(Int32(bitPattern: place.column)) + 0.5 - cast.values.z) * 2 - 0.5
        let down = (Float(Int32(bitPattern: place.row)) + 0.5 - cast.values.w) * 2 - 0.5
        guard across > -2, down > -2, across < Float(width &+ 1), down < Float(height &+ 1) else { return }
        let distance = Raster<Float>.bilinear(
            across: across,
            down: down,
            value: { column, row in
                distances[Swift.min(Swift.max(Int32(truncatingIfNeeded: row), 0), height &- 1) &* width &+ Swift.min(Swift.max(Int32(truncatingIfNeeded: column), 0), width &- 1)]
            },
            mixing: { $0 + ($1 - $0) * $2 }
        )
        let portion = cast.portion(distance)
        guard portion > 0 else { return }
        canvas.update(x, y) { color.composited(over: $0, coverage: portion) }
    }
}
