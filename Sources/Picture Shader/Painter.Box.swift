extension Painter {
    package struct Box {
        let left: Int32
        let top: Int32
        let right: Int32
        let bottom: Int32

        @inline(always)
        package init(_ corners: SIMD4<Int32>) {
            left = corners.x
            top = corners.y
            right = corners.z
            bottom = corners.w
        }
    }
}

extension Painter.Box {
    @inline(always)
    var columns: Int32 { right &- left }

    @inline(always)
    var rows: Int32 { bottom &- top }

    @inline(always)
    func contains(_ x: Int32, _ y: Int32) -> Bool {
        x >= left && x < right && y >= top && y < bottom
    }

    @inline(always)
    func index(_ x: Int32, _ y: Int32) -> Int32 {
        (y &- top) &* columns &+ (x &- left)
    }

    @inline(always)
    func pixel(_ place: Shader.Place) -> (x: Int32, y: Int32)? {
        let x = left &+ Int32(bitPattern: place.column)
        let y = top &+ Int32(bitPattern: place.row)
        return x < right && y < bottom ? (x, y) : nil
    }
}
