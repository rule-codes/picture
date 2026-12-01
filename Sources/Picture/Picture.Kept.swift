extension Picture {
    /// What those who make pictures keep from one picture to the next, one value of each type: a table of what was
    /// painted before, a drawing built once. It is plain and not `Sendable`: whoever draws owns it, and lends it to
    /// one making of a picture at a time.
    public final class Kept {
        var values: [ObjectIdentifier: AnyObject] = [:]

        public init() {}
    }
}

extension Picture.Kept {
    /// The value of a type, made now where none is kept.
    public func value<Value: AnyObject>(_ type: Value.Type = Value.self, make: () -> Value) -> Value {
        if let kept = values[ObjectIdentifier(type)] as? Value { return kept }
        let made = make()
        values[ObjectIdentifier(type)] = made
        return made
    }
}
