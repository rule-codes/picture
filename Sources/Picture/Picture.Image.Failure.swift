extension Picture.Image {
    public struct Failure: Sendable {
        public let error: any Swift.Error

        let same: @Sendable (Picture.Image.Failure) -> Bool

        let hashing: @Sendable (inout Hasher) -> Void

        public init<Value: Swift.Error & Hashable>(_ error: Value) {
            self.error = error
            self.same = { other in (other.error as? Value) == error }
            self.hashing = { hasher in
                hasher.combine(ObjectIdentifier(Value.self))
                hasher.combine(error)
            }
        }
    }
}

extension Picture.Image.Failure {
    public func error<Value: Swift.Error>(as type: Value.Type) -> Value? {
        error as? Value
    }
}

extension Picture.Image.Failure: Hashable {
    public static func == (first: Self, second: Self) -> Bool {
        first.same(second)
    }

    public func hash(into hasher: inout Hasher) {
        hashing(&hasher)
    }
}

extension Picture.Image.Failure: CustomStringConvertible {
    public var description: Swift.String {
        Swift.String(describing: error)
    }
}
