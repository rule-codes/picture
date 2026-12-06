extension Painter {
    /// One triangle that covers the whole target: three corners, one instance.
    package struct Whole: Shader.Vertex {
        @inline(always)
        package init(_ arguments: Shader.Arguments) {}
    }
}

extension Painter.Whole {
    @inline(always)
    package func run(vertex: UInt32, instance: UInt32) -> Shader.Corner {
        Shader.Corner(position: SIMD4(Float((vertex << 1) & 2) * 2 - 1, 1 - Float(vertex & 2) * 2, 0, 1))
    }
}
