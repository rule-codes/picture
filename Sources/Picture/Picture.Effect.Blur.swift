extension Picture.Effect {
    public struct Blur: Sendable, Hashable {
        public var deviation: Double

        public init(deviation: Double) {
            self.deviation = deviation
        }
    }
}

extension Picture.Effect.Blur {
    public func followed(by other: Self) -> Self {
        Self(deviation: (deviation * deviation + other.deviation * other.deviation).squareRoot())
    }
}
