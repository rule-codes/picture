import Numeric
public import Vector

extension Picture.Glass {
    public struct Shadow: Sendable, Hashable {
        public var color: Picture.Color

        public var softness: Double

        public var offset: Vector<2, Double>

        public init(
            color: Picture.Color = Picture.Color(red: 0, green: 0, blue: 0, alpha: 0.2),
            softness: Double = 16,
            offset: Vector<2, Double> = Vector([0, 6])
        ) {
            self.color = color
            self.softness = softness
            self.offset = offset
        }
    }
}

extension Picture.Glass.Shadow {
    public func share(at distance: Double) -> Double {
        guard softness > 0 else { return distance <= 0 ? 1 : 0 }
        let x = 1.7 * distance / softness
        guard x < 700 else { return 0 }
        return 1 / (1 + Double.exp(x))
    }
}

extension Picture.Glass.Shadow {
    public func with(alpha: Float) -> Self {
        var shadow = self
        shadow.color = color.with(alpha: alpha)
        return shadow
    }
}
