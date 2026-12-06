extension Painter {
    /// A layer's sheet that is a texture, laid on a sheet that is a texture by the GPU's blending. By its kind it
    /// gives the layer's pixel times its opacity and the clip's share, to put over the pixel or to multiply with
    /// it; or no colour and the share of the pixel to take away, for a layer that keeps the pixel only where it
    /// is (kind one) or only where it is not (kind two).
    ///
    /// It is handed what `Painter.Composite` is handed, with the layer's sheet as a texture, and reads the boxes
    /// of the two sheets only, not their pixels on the heap.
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
        let x = canvas.sheet.box.left &+ Int32(point.x.rounded(.down))
        let y = canvas.sheet.box.top &+ Int32(point.y.rounded(.down))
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
