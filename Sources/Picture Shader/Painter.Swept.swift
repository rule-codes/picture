extension Painter {
    /// What one edge of a shape adds to a pixel's winding: the height of the edge within the pixel's row, negative
    /// going up, times the share of the pixel that lies right of the edge. A pixel wholly right of the edge takes
    /// the whole height, one wholly left of it nothing.
    ///
    /// It is given in two parts whose sum it is, the nearest sixty-fourth in red and the rest in green: a texture of
    /// half floats adds sixty-fourths up without loss, and the small rests with little, where one number to a pixel
    /// would lose a part of every edge added to a winding of several.
    package struct Swept: Shader.Fragment {
        @inline(always)
        package init(_ arguments: Shader.Arguments) {}
    }
}

extension Painter.Swept {
    @inline(always)
    package func run(at point: SIMD2<Float>, _ handed: Shader.Handed) -> SIMD4<Float> {
        let edge = handed.first
        let pixel = (point.x - handed.second.x).rounded(.down)
        let top = (point.y - handed.second.y).rounded(.down)
        let share = Self.share(edge, pixel, top)
        let coarse = (share * 64).rounded(.toNearestOrEven) / 64
        return SIMD4(coarse, share - coarse, 0, 0)
    }

    /// What an edge adds to the pixel in a column of a row.
    @inline(always)
    static func share(_ edge: SIMD4<Float>, _ pixel: Float, _ top: Float) -> Float {
        let bottom = top + 1
        let rising = edge.y > edge.w
        let from = rising ? SIMD2(edge.z, edge.w) : SIMD2(edge.x, edge.y)
        let to = rising ? SIMD2(edge.x, edge.y) : SIMD2(edge.z, edge.w)
        guard to.y > top, from.y < bottom, to.y > from.y else { return 0 }
        let slope = (to.x - from.x) / (to.y - from.y)
        let first = Swift.max(top, from.y)
        let last = Swift.min(bottom, to.y)
        let a = from.x + (first - from.y) * slope
        let b = from.x + (last - from.y) * slope
        let height = (last - first) * (rising ? -1 : 1)
        // WHY: Measured from the pixel's right side, so that the numbers stay small where the edge is near.
        let near = pixel + 1 - Swift.min(a, b)
        let far = pixel + 1 - Swift.max(a, b)
        if far >= 1 { return height }
        if near <= 0 { return 0 }
        if near - far < 1e-3 { return height * Swift.min(Swift.max(0.5 * (near + far), 0), 1) }
        return height * (within(near) - within(far)) / (near - far)
    }

    /// The area between 0 and a distance of a strip that is as tall as the distance, up to one.
    @inline(always)
    static func within(_ distance: Float) -> Float {
        distance <= 0 ? 0 : distance < 1 ? 0.5 * distance * distance : distance - 0.5
    }
}
