import Matrix
import Numeric

extension Painter {
    /// Bodies as trees of boxes over triangles: each node two vectors, each triangle its three corners and normals.
    struct Solids {
        let nodes: Shader.Buffer<SIMD4<Float>>
        let triangles: Shader.Buffer<SIMD4<Float>>
    }
}

extension Painter.Solids {
    @inline(always)
    private static func triple(_ vector: SIMD4<Float>) -> Vector<3, Float> { Vector([vector.x, vector.y, vector.z]) }

    @inline(always)
    func corner(_ triangle: Int32, _ corner: Int32) -> Vector<3, Float> { Self.triple(triangles[6 &* triangle &+ corner]) }

    /// Where a ray next meets a body: the triangle, the distance and the normal there.
    @inline(always)
    func next(root: Int32, least: Float, _ ray: Refraction.Trace<Float>.Ray) -> Refraction.Trace<Float>.Surface? {
        let origin = ray.origin
        let direction = ray.direction
        let inverse = Vector<3, Float>([1 / direction[0], 1 / direction[1], 1 / direction[2]])
        var u: Float = 0
        var v: Float = 0
        var triangle: Int32 = -1
        let reach = Bounding.Hierarchy<Float>.walk(
            from: Ordinal(UInt(clamping: Int(root))),
            origin: origin,
            inverse: inverse,
            box: { Bounding.Box(lower: Self.triple(nodes[2 &* Int32(truncatingIfNeeded: $0)]), upper: Self.triple(nodes[2 &* Int32(truncatingIfNeeded: $0) &+ 1])) },
            node: { index in
                let place = Int32(truncatingIfNeeded: index)
                return (Int(nodes[2 &* place].w), Int(nodes[2 &* place &+ 1].w))
            },
            hit: { position, reach in
                let number = Int32(truncatingIfNeeded: position)
                guard number != ray.from else { return nil }
                let a = corner(number, 0)
                let along = corner(number, 1) - a
                let aside = corner(number, 2) - a
                let p = direction.cross(aside)
                let determinant = along.dot(p)
                guard determinant != 0 else { return nil }
                let offset = origin - a
                let first = offset.dot(p) / determinant
                guard first >= -1e-5, first <= 1.00001 else { return nil }
                let q = offset.cross(along)
                let second = direction.dot(q) / determinant
                guard second >= -1e-5, first + second <= 1.00001 else { return nil }
                let t = aside.dot(q) / determinant
                guard t > least, t < reach else { return nil }
                u = first
                v = second
                triangle = number
                return t
            }
        )
        guard triangle >= 0 else { return nil }
        let mixed = corner(triangle, 3).scaled(by: 1 - u - v) + corner(triangle, 4).scaled(by: u) + corner(triangle, 5).scaled(by: v)
        let size = mixed.length
        return .init(
            distance: reach,
            normal: size > 0 ? Vector([mixed[0] / size, mixed[1] / size, mixed[2] / size]) : Vector([0, 0, 1]),
            number: triangle
        )
    }
}

extension Painter {
    /// A pixel whose alpha lies between none and one, and whose colours lie between none and its alpha.
    @inline(always)
    static func held(_ vector: SIMD4<Float>) -> Painter.Pixel {
        let alpha = Swift.min(Swift.max(vector.w, 0), 1)
        return Painter.Pixel(color: Painter.Pixel(vector).color.map { Swift.min(Swift.max($0, 0), alpha) }, alpha: alpha)
    }

    @inline(always)
    static func length(_ x: Float, _ y: Float) -> Float { (x * x + y * y).squareRoot() }
}

extension Painter {
    /// The pixel of a glass that bends what is behind it by its surface alone.
    @inline(always)
    static func bent(
        _ model: Painter.Model,
        _ stage: Painter.Stage,
        _ behind: Painter.Behind,
        level: Int32,
        frosting: Float,
        normal: Vector<3, Float>,
        _ point: Point<2, Float>
    ) -> Painter.Pixel {
        let bend = model.body.z
        let x = bend * normal[0]
        let y = bend * -normal[1]
        let linear = stage.linear
        let read = behind.read(
            level,
            point[0] + (linear.x * x + linear.y * y),
            point[1] + (linear.z * x + linear.w * y),
            frosting: frosting
        )
        return model.tint.composited(over: model.adapted(read))
    }
}
