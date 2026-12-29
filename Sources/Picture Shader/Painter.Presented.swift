extension Painter {
    package struct Presented: Shader.Fragment {
        let source: Shader.Texture
        let levels: Painter.Levels

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            source = arguments.texture(0)
            levels = Painter.Levels(bounds: arguments[0])
        }
    }
}

extension Painter.Presented {
    @inline(always)
    package func run(at point: SIMD2<Float>, _ handed: Shader.Handed) -> SIMD4<Float> {
        let place = Shader.Place(column: UInt32(bitPattern: Painter.whole(point.x.rounded(.down))), row: UInt32(bitPattern: Painter.whole(point.y.rounded(.down))))
        let bgra = levels.encoded(Painter.Pixel(source.read(at: place)))
        return SIMD4(Float(bgra.z), Float(bgra.y), Float(bgra.x), Float(bgra.w)) / 255
    }
}
