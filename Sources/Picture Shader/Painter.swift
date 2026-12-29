package enum Painter {}

extension Painter {
    @inline(always)
    static func whole(_ value: Float) -> Int32 {
        guard value > -0x1p30, value < 0x1p30 else { return value > 0 ? 1 << 30 : -1 << 30 }
        return Int32(value)
    }
}
