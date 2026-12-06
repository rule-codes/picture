extension Painter {
    /// Up to four grains applied one after another to a sheet that is a texture, into a sheet that is one: at each
    /// pixel of the target the source's pixel there, transparent beyond the source, changed by each grain as
    /// `Painter.Grain` changes it. What each grain changes at the pixel is read from a texture `Painter.Grit` filled
    /// over the target's frame. No sheet's pixels are read from or written to the heap.
    package struct Grained: Shader.Fragment {
        let source: Shader.Texture
        let changes: Shader.Texture
        let frame: Painter.Box
        let box: Painter.Box
        let count: Int32

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            source = arguments.texture(0)
            changes = arguments.texture(1)
            frame = Painter.Box(arguments[0][0])
            box = Painter.Box(arguments[1][0])
            count = arguments[2][0]
        }
    }
}

extension Painter.Grained {
    @inline(always)
    package func run(at point: SIMD2<Float>, _ handed: Shader.Handed) -> SIMD4<Float> {
        let column = Int32(point.x.rounded(.down))
        let row = Int32(point.y.rounded(.down))
        let x = frame.left &+ column
        let y = frame.top &+ row
        var pixel = Painter.Pixel.transparent
        if box.contains(x, y) {
            pixel = Painter.Pixel(source.read(at: Shader.Place(column: UInt32(bitPattern: x &- box.left), row: UInt32(bitPattern: y &- box.top))))
        }
        let change = changes.read(at: Shader.Place(column: UInt32(bitPattern: column), row: UInt32(bitPattern: row)))
        if count > 0 { pixel = Noise<2, Float>.Grain.pixel(pixel, change: change.x) }
        if count > 1 { pixel = Noise<2, Float>.Grain.pixel(pixel, change: change.y) }
        if count > 2 { pixel = Noise<2, Float>.Grain.pixel(pixel, change: change.z) }
        if count > 3 { pixel = Noise<2, Float>.Grain.pixel(pixel, change: change.w) }
        return pixel.vector
    }
}
