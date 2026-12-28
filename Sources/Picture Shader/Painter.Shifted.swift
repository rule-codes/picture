extension Painter {
    package struct Shifted: Shader.Fragment {
        let source: Shader.Texture
        let drift: Shader.Texture
        let frame: Painter.Box
        let box: Painter.Box

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            source = arguments.texture(0)
            drift = arguments.texture(1)
            frame = Painter.Box(arguments[0][0])
            box = Painter.Box(arguments[1][0])
        }
    }
}

extension Painter.Shifted {
    @inline(always)
    package func run(at point: SIMD2<Float>, _ handed: Shader.Handed) -> SIMD4<Float> {
        let column = Painter.whole(point.x.rounded(.down))
        let row = Painter.whole(point.y.rounded(.down))
        let moved = drift.read(at: Shader.Place(column: UInt32(bitPattern: column), row: UInt32(bitPattern: row)))
        let across = Float(frame.left &+ column) + 0.5 + moved.x
        let down = Float(frame.top &+ row) + 0.5 + moved.y
        guard across.isFinite, down.isFinite, box.columns > 0, box.rows > 0 else { return .zero }
        let columns = box.columns
        let rows = box.rows
        return Painter.bilinear(across - Float(box.left) - 0.5, down - Float(box.top) - 0.5) { column, row in
            guard column >= 0, column < columns, row >= 0, row < rows else { return .transparent }
            return Painter.Pixel(source.read(at: Shader.Place(column: UInt32(bitPattern: column), row: UInt32(bitPattern: row))))
        }
        .vector
    }
}
