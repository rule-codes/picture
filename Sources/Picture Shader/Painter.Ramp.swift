extension Painter {
    package enum Ramp {}
}

extension Painter.Ramp {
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
