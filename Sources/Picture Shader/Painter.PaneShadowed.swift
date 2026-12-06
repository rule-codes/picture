import Matrix
import Numeric

extension Painter {
    /// A pane's shadow around it, from its region's distance.
    package struct PaneShadowed: Shader.Kernel {
        let stage: Painter.Stage
        let canvas: Painter.Canvas
        let laid: Laid
        let color: Painter.Pixel
        let cast: Cast

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            stage = Painter.Stage(arguments, 1)
            canvas = stage.canvas(arguments, 0, clip: 6)
            laid = Laid(arguments, region: 2, 3)
            color = Painter.Pixel(arguments[4][0] as SIMD4<Float>)
            cast = Cast(values: arguments[5][0])
        }
    }
}

extension Painter.PaneShadowed {
    @inline(always)
    package func run(at place: Shader.Place) {
        guard let (x, y) = stage.area.pixel(place) else { return }
        let point = laid.map.centre(Int32(bitPattern: place.column), Int32(bitPattern: place.row))
        let away = laid.pane.region.sample(point[0] - cast.values.z, point[1] - cast.values.w).distance
        let portion = cast.portion(away)
        guard portion > 0 else { return }
        canvas.update(x, y) { color.composited(over: $0, coverage: portion) }
    }
}
