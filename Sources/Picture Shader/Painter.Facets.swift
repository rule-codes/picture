import Attenuation
import Numeric
import Raster

extension Painter {
    /// Triangles in rows of vectors, and for each tile of an area those that reach it.
    package struct Facets {
        let rows: Shader.Buffer<SIMD4<Float>>
        /// How many vectors a triangle takes: its three corners and their depths come first.
        let stride: Int32
        let offsets: Shader.Buffer<Int32>
        let numbers: Shader.Buffer<Int32>

        @inline(always)
        init(_ arguments: Shader.Arguments, _ buffer: Int32, stride: Int32) {
            rows = arguments[buffer]
            offsets = arguments[buffer &+ 1]
            numbers = arguments[buffer &+ 2]
            self.stride = stride
        }
    }
}

extension Painter.Facets {
    /// A triangle's vector.
    @inline(always)
    func row(_ triangle: Int32, _ number: Int32) -> SIMD4<Float> { rows[triangle &* stride &+ number] }

    /// Three numbers, one to a corner, mixed by weights.
    @inline(always)
    static func mixed(_ weights: SIMD4<Float>, _ a: SIMD4<Float>, _ b: SIMD4<Float>, _ c: SIMD4<Float>) -> SIMD4<Float> {
        SIMD4(repeating: weights.x) * a + SIMD4(repeating: weights.y) * b + SIMD4(repeating: weights.z) * c
    }

    /// A triangle of three rows, x, y and depth, made ready as `Raster.Facet`.
    @inline(always)
    static func facet(_ a: SIMD4<Float>, _ b: SIMD4<Float>, _ c: SIMD4<Float>) -> Raster<Float>.Facet<Float>? {
        Raster<Float>.Facet<Float>([Point(x: a.x, y: a.y, z: a.z), Point(x: b.x, y: b.y, z: b.z), Point(x: c.x, y: c.y, z: c.z)])
    }

    /// The corners' weights at a point of a triangle, or nil where `Raster.Facet` does not take it.
    @inline(always)
    static func weights(_ a: SIMD4<Float>, _ b: SIMD4<Float>, _ c: SIMD4<Float>, _ x: Float, _ y: Float) -> SIMD4<Float>? {
        guard let facet = facet(a, b, c), let sample = facet.sample(x: x, y: y) else { return nil }
        return SIMD4(sample.weights[0], sample.weights[1], sample.weights[2], 0)
    }

    @inline(always)
    func weights(_ triangle: Int32, _ x: Float, _ y: Float) -> SIMD4<Float>? {
        Self.weights(row(triangle, 0), row(triangle, 1), row(triangle, 2), x, y)
    }

    /// The corners' shares of what follows perspective, from their weights in the raster's plane.
    @inline(always)
    func shares(_ triangle: Int32, _ weights: SIMD4<Float>) -> SIMD4<Float>? {
        guard
            let shares = Raster<Float>.Facet<Float>.shares(
                [weights.x, weights.y, weights.z],
                over: [row(triangle, 0).w, row(triangle, 1).w, row(triangle, 2).w]
            )
        else { return nil }
        return SIMD4(shares[0], shares[1], shares[2], 0)
    }

    /// Calls `body` with every point of a box a triangle of a tile covers, with its depth there. The points lie
    /// `fine` to a side, a row of them after another.
    @inline(always)
    func visit(tile: Int32, left: Float, top: Float, side: Float, fine: Int32, _ body: (_ point: Int32, _ triangle: Int32, _ depth: Float) -> Void) {
        let right = left + side
        let bottom = top + side
        let step = side / Float(fine)
        var at = offsets[tile]
        let end = offsets[tile &+ 1]
        while at < end {
            let number = numbers[at]
            at &+= 1
            let a = row(number, 0)
            let b = row(number, 1)
            let c = row(number, 2)
            guard Swift.min(a.x, Swift.min(b.x, c.x)) <= right, Swift.max(a.x, Swift.max(b.x, c.x)) >= left, Swift.min(a.y, Swift.min(b.y, c.y)) <= bottom,
                Swift.max(a.y, Swift.max(b.y, c.y)) >= top, let facet = Self.facet(a, b, c)
            else { continue }
            var point: Int32 = 0
            while point < fine &* fine {
                let x = left + (Float(point % fine) + 0.5) * step
                let y = top + (Float(point / fine) + 0.5) * step
                if let sample = facet.sample(x: x, y: y) {
                    body(point, number, sample.depth)
                }
                point &+= 1
            }
        }
    }
}
