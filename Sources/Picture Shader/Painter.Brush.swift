extension Painter {
    package struct Brush: Shader.Fragment {
        let paint: Painter.Paint
        let winding: Painter.Winding

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            paint = Painter.Paint(arguments)
            winding = Painter.Winding(arguments.texture(0), arguments[12][0], arguments[13][0])
        }
    }
}

extension Painter.Brush {
    @inline(always)
    package func run(at point: SIMD2<Float>, _ handed: Shader.Handed) -> SIMD4<Float> {
        let x = paint.canvas.sheet.box.left &+ Painter.whole(point.x.rounded(.down))
        let y = paint.canvas.sheet.box.top &+ Painter.whole(point.y.rounded(.down))
        let place = Shader.Place(column: UInt32(bitPattern: x &- paint.area.left), row: UInt32(bitPattern: y &- paint.area.top))
        let covered = winding.share(at: place) * paint.canvas.share(x, y)
        guard covered > 0 else { return .zero }
        return paint.source(x, y).composited(over: .transparent, coverage: covered).vector
    }
}
