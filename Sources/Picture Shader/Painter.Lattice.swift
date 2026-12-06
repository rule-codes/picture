import Matrix

extension Painter {
    /// The gradients of a block of lattice points, laid out x fastest, then y, then z.
    package struct Lattice: Shader.Kernel {
        let table: Shader.Buffer<SIMD4<Float>>
        let seed: SIMD2<UInt64>
        let origin: SIMD4<UInt32>
        let size: SIMD4<Int32>

        @inline(always)
        package init(_ arguments: Shader.Arguments) {
            table = arguments[0]
            seed = arguments[1][0]
            origin = arguments[2][0]
            size = arguments[3][0]
        }
    }
}

extension Painter.Lattice {
    @inline(always)
    package func run(at place: Shader.Place) {
        let index = Int32(bitPattern: place.column)
        guard index < size.x &* size.y &* size.z else { return }
        let x = UInt32(bitPattern: index % size.x)
        let y = UInt32(bitPattern: (index / size.x) % size.y)
        let z = UInt32(bitPattern: index / (size.x &* size.y))
        let gradient = Noise<3, Float>(seed: Threefry.Key(seed.x, seed.y))
            .gradient(at: Vector([origin.x &+ x, origin.y &+ y, origin.z &+ z]))
        table[index] = SIMD4(gradient[0], gradient[1], gradient[2], 0)
    }
}
