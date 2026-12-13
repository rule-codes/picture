extension Picture {
    public final class Kept {
        var values: [ObjectIdentifier: AnyObject] = [:]

        public init() {}
    }
}

extension Picture.Kept {
    public func value<Value: AnyObject>(_ type: Value.Type = Value.self, make: () -> Value) -> Value {
        if let kept = values[ObjectIdentifier(type)] as? Value { return kept }
        let made = make()
        values[ObjectIdentifier(type)] = made
        return made
    }
}
