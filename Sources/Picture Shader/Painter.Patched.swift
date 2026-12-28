extension Painter {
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
        let column = Painter.whole((point.x - handed.second.x).rounded(.down))
        let row = Painter.whole((point.y - handed.second.y).rounded(.down))
        let start = Int32(bitPattern: handed.flat.x)
        let columns = Int32(bitPattern: handed.flat.y)
        return SIMD4(values[start &+ row &* columns &+ column], 0, 0, 0)
    }
}
