extension Painter {
    /// A value to a pixel of a part of a texture, from values worked out beforehand, row by row.
    package struct Patched: Shader.Fragment {
        let values: Shader.Buffer<Float>

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            values = arguments[3]
        }
    }
}

extension Painter.Patched {
    @inline(always)
    package func run(at point: SIMD2<Float>, _ handed: Shader.Handed) -> SIMD4<Float> {
        let column = Int32((point.x - handed.second.x).rounded(.down))
        let row = Int32((point.y - handed.second.y).rounded(.down))
        let start = Int32(bitPattern: handed.flat.x)
        let columns = Int32(bitPattern: handed.flat.y)
        return SIMD4(values[start &+ row &* columns &+ column], 0, 0, 0)
    }
}
