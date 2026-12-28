extension Painter {
    package struct Winding {
        let page: Shader.Texture
        let spot: SIMD4<Int32>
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
        return Self.share(page.read(at: read), odd: spot.z != 0)
    }

    @inline(always)
    static func share(_ held: SIMD4<Float>, odd: Bool) -> Float {
        let winding = (held.x + held.y).magnitude
        return odd ? (winding - 2 * (winding / 2).rounded(.toNearestOrEven)).magnitude : Swift.min(winding, 1)
    }
}
