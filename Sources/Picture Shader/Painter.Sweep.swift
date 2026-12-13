extension Painter {
    package struct Sweep: Shader.Vertex {
        let ends: Shader.Buffer<SIMD4<Float>>
        let parts: Shader.Buffer<SIMD4<Int32>>
        let size: SIMD4<Float>

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            ends = arguments[0]
            parts = arguments[1]
            size = arguments[2][0]
        }
    }
}

extension Painter.Sweep {
    @inline(always)
    package func run(vertex: UInt32, instance: UInt32) -> Shader.Corner {
        let edge = ends[Int32(bitPattern: instance)]
        let part = parts[Int32(bitPattern: instance)]
        let columns = Float(part.z)
        let rows = Float(part.w)
        let left = Swift.min(Swift.max(Swift.min(edge.x, edge.z).rounded(.down), 0), columns)
        let top = Swift.min(Swift.max(Swift.min(edge.y, edge.w).rounded(.down), 0), rows)
        let bottom = Swift.min(Swift.max(Swift.max(edge.y, edge.w).rounded(.up), 0), rows)
        let right = vertex == 1 || vertex >= 4
        let low = vertex >= 2 && vertex != 4
        let x = Float(part.x) + (right ? columns : left)
        let y = Float(part.y) + (low ? bottom : top)
        return Shader.Corner(
            position: SIMD4(2 * x / size.x - 1, 1 - 2 * y / size.y, 0, 1),
            handed: Shader.Handed(first: edge, second: SIMD4(Float(part.x), Float(part.y), 0, 0))
        )
    }
}
