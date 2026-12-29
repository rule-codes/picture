extension Painter {
    package struct Layered: Shader.Fragment {
        let canvas: Painter.Canvas
        let layer: Shader.Texture
        let box: Painter.Box
        let opacity: Float
        let kind: Int32

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            let modes: SIMD4<Int32> = arguments[7][0]
            canvas = Painter.Canvas(
                Painter.Sheet(arguments[0], Painter.Box(arguments[1][0])),
                clip: Painter.Coverage(arguments[5], Painter.Box(arguments[6][0])),
                modes.z != 0
            )
            layer = arguments.texture(0)
            box = Painter.Box(arguments[4][0])
            opacity = arguments[8][0]
            kind = modes.x
        }
    }
}

extension Painter.Layered {
    @inline(always)
    package func run(at point: SIMD2<Float>, _ handed: Shader.Handed) -> SIMD4<Float> {
        let x = canvas.sheet.box.left &+ Painter.whole(point.x.rounded(.down))
        let y = canvas.sheet.box.top &+ Painter.whole(point.y.rounded(.down))
        var pixel = SIMD4<Float>.zero
        if box.contains(x, y) {
            pixel = layer.read(at: Shader.Place(column: UInt32(bitPattern: x &- box.left), row: UInt32(bitPattern: y &- box.top))) * opacity
        }
        let share = canvas.share(x, y)
        if kind == 1 { return SIMD4(0, 0, 0, share * (1 - pixel.w)) }
        if kind == 2 { return SIMD4(0, 0, 0, share * pixel.w) }
        return pixel * share
    }
}
