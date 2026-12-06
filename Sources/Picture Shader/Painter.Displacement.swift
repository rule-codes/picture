import Matrix

extension Painter {
    /// Where a displacement moves each pixel of raster space: out to the effect's plane, along two fields of noise,
    /// and back.
    package struct Displacement {
        let back: Matrix<2, 3, Float>
        let forth: Matrix<2, 3, Float>
        /// The field's frequency, its amount and its third coordinate.
        let field: SIMD4<Float>
        let across: Painter.Gradients
        let along: Painter.Gradients

        @inline(always)
        init(
            back: Matrix<2, 3, Float>,
            forth: Matrix<2, 3, Float>,
            field: SIMD4<Float>,
            seeds: SIMD4<UInt64>,
            tables: (Shader.Buffer<SIMD4<Float>>, Shader.Buffer<SIMD4<Float>>),
            origins: Shader.Buffer<SIMD4<UInt32>>,
            sizes: Shader.Buffer<SIMD4<Int32>>
        ) {
            self.back = back
            self.forth = forth
            self.field = field
            across = .init(seed: Threefry.Key(seeds.x, seeds.y), table: tables.0, origin: origins[0], size: sizes[0])
            along = .init(seed: Threefry.Key(seeds.z, seeds.w), table: tables.1, origin: origins[1], size: sizes[1])
        }
    }
}

extension Painter.Displacement {
    @inline(always)
    func place(_ x: Int32, _ y: Int32) -> Point<2, Float> {
        let point = back.centre(x, y)
        let u = point[0] * field.x
        let v = point[1] * field.x
        return forth(point[0] + field.y * across.value(u, v, field.z), point[1] + field.y * along.value(u, v, field.z))
    }
}
