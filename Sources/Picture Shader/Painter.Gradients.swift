import Matrix

extension Painter {
    /// A field of noise and the gradients of a block of its lattice worked out beforehand.
    package struct Gradients {
        let seed: Threefry.Key
        let table: Shader.Buffer<SIMD4<Float>>
        let origin: SIMD4<UInt32>
        let size: SIMD4<Int32>
    }
}

extension Painter.Gradients {
    @inline(always)
    func value(_ x: Float, _ y: Float, _ z: Float) -> Float {
        Self.value(seed.first, seed.second, table, origin.x, origin.y, origin.z, size.x, size.y, size.z, x, y, z)
    }

    /// The field's value, its gradients read from the table or, outside its block, worked out.
    @inline(never)
    static func value(
        _ first: UInt64,
        _ second: UInt64,
        _ table: Shader.Buffer<SIMD4<Float>>,
        _ left: UInt32,
        _ top: UInt32,
        _ near: UInt32,
        _ columns: Int32,
        _ rows: Int32,
        _ layers: Int32,
        _ x: Float,
        _ y: Float,
        _ z: Float
    ) -> Float {
        let noise = Noise<3, Float>(seed: Threefry.Key(first, second))
        return noise.value(at: Point([x, y, z])) { cell, corner in
            let lattice = Noise<3, Float>.corner(Ordinal(UInt(corner)), of: cell)
            let x = lattice[0] &- left
            let y = lattice[1] &- top
            let z = lattice[2] &- near
            guard columns > 0, x < UInt32(bitPattern: columns), y < UInt32(bitPattern: rows), z < UInt32(bitPattern: layers) else {
                return noise.gradient(at: lattice)
            }
            let held = table[(Int32(bitPattern: z) &* rows &+ Int32(bitPattern: y)) &* columns &+ Int32(bitPattern: x)]
            return Vector([held.x, held.y, held.z])
        }
    }
}
