public import Refraction

extension Picture.Glass {
    public struct Body: Sendable, Hashable {
        public var medium: Refraction.Cauchy<Double>

        public init(index: Refraction.Index<Double> = 1.5, abbe: Double = 45) {
            self.medium = .init(index: index, abbe: abbe)
        }
    }
}

extension Picture.Glass.Body {
    public var index: Refraction.Index<Double> {
        Swift.max(medium.index, .vacuum)
    }

    public func index(at wavelength: Refraction.Wavelength<Double>) -> Refraction.Index<Double> {
        Swift.max(Refraction.Cauchy(index: index, abbe: medium.abbe).index(at: wavelength), .vacuum)
    }

    public func enlargement(radius: Double, distance: Double) -> Double {
        guard index > .vacuum, radius > 0 else { return 1 }
        return Refraction.Ball(index: index, radius: radius).enlargement(at: distance)
    }
}
