extension Painter {
    /// A gradient's ramp: stops whose bounds never fall, each with one over its gap from the stop before, read the
    /// same way by the renderer in pure Swift and on the GPU.
    package enum Ramp {}
}

extension Painter.Ramp {
    /// The value at a parameter among `count` stops: the first stop's at or before its bound, and for a parameter
    /// that is not a number; the last one's from the last bound on; between two stops `mixing` of theirs by the way
    /// from the first times one over the gap. `empty` without stops.
    @inline(__always)
    package static func value<Value>(
        at parameter: Float,
        count: Int32,
        empty: Value,
        bound: (Int32) -> Float,
        reciprocal: (Int32) -> Float,
        value: (Int32) -> Value,
        mixing: (Value, Value, Float) -> Value
    ) -> Value {
        guard count > 0 else { return empty }
        guard parameter > bound(0) else { return value(0) }
        var stop: Int32 = 1
        while stop < count {
            if parameter < bound(stop) {
                return mixing(value(stop &- 1), value(stop), (parameter - bound(stop &- 1)) * reciprocal(stop))
            }
            stop &+= 1
        }
        return value(count &- 1)
    }
}
