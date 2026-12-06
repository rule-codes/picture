extension Painter {
    /// A texture read between its places: the target's pixel at a point shows the texture at the point moved by
    /// an offset.
    package struct Shown: Shader.Fragment {
        let source: Shader.Texture
        let offset: SIMD2<Float>

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            source = arguments.texture(0)
            let moved: SIMD4<Float> = arguments[0][0]
            offset = SIMD2(moved.x, moved.y)
        }
    }
}

extension Painter.Shown {
    @inline(always)
    package func run(at point: SIMD2<Float>, _ handed: Shader.Handed) -> SIMD4<Float> {
        source.sample(at: point + offset)
    }
}
