extension Painter {
    /// The coverage of a shape read from its part of a texture that holds windings, as `Painter.Sweep` and
    /// `Painter.Swept` draw them: a pixel's winding held to one under nonzero, and folded under even-odd.
    package struct Winding {
        let page: Shader.Texture
        /// The corner of the shape's part in the texture, whether its rule is even-odd, and whether the shape is
        /// a rectangle with level and upright sides, which has no part in the texture.
        let spot: SIMD4<Int32>
        /// The sides of such a rectangle in pixels counted from its area's corner: left, top, right and bottom.
        let sides: SIMD4<Float>

        @inline(always)
        init(_ page: Shader.Texture, _ spot: SIMD4<Int32>, _ sides: SIMD4<Float>) {
            self.page = page
            self.spot = spot
            self.sides = sides
        }
    }
}

extension Painter.Winding {
    /// The share of the pixel at a place of the part that the shape covers.
    @inline(always)
    func share(at place: Shader.Place) -> Float {
        if spot.w != 0 {
            let x = Float(place.column)
            let y = Float(place.row)
            let across = Swift.min(Swift.max(sides.z - x, 0), 1) - Swift.min(Swift.max(sides.x - x, 0), 1)
            let down = Swift.min(Swift.max(sides.w - y, 0), 1) - Swift.min(Swift.max(sides.y - y, 0), 1)
            return across * down
        }
        let read = Shader.Place(column: UInt32(bitPattern: spot.x) &+ place.column, row: UInt32(bitPattern: spot.y) &+ place.row)
        let held = page.read(at: read)
        let winding = abs(held.x + held.y)
        return spot.z != 0 ? abs(winding - 2 * (winding / 2).rounded(.toNearestOrEven)) : Swift.min(winding, 1)
    }
}
