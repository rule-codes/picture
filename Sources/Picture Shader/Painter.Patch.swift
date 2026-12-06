extension Painter {
    /// One rectangle to a part of a texture: six corners to an instance, a part to an instance.
    package struct Patch: Shader.Vertex {
        /// For each part, its corner in the texture, and its columns and rows.
        let parts: Shader.Buffer<SIMD4<Int32>>
        /// For each part, where its values begin.
        let starts: Shader.Buffer<Int32>
        /// The texture's columns and rows.
        let size: SIMD4<Float>

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            parts = arguments[0]
            starts = arguments[1]
            size = arguments[2][0]
        }
    }
}

extension Painter.Patch {
    @inline(always)
    package func run(vertex: UInt32, instance: UInt32) -> Shader.Corner {
        let part = parts[Int32(bitPattern: instance)]
        let right = vertex == 1 || vertex >= 4
        let low = vertex >= 2 && vertex != 4
        let x = Float(part.x) + (right ? Float(part.z) : 0)
        let y = Float(part.y) + (low ? Float(part.w) : 0)
        return Shader.Corner(
            position: SIMD4(2 * x / size.x - 1, 1 - 2 * y / size.y, 0, 1),
            handed: Shader.Handed(
                second: SIMD4(Float(part.x), Float(part.y), 0, 0),
                flat: SIMD4(UInt32(bitPattern: starts[Int32(bitPattern: instance)]), UInt32(bitPattern: part.z), 0, 0)
            )
        )
    }
}
