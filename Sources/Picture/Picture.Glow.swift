extension Picture {
    public struct Glow: Sendable, Hashable {
        public var deviation: Double
        public var strength: Double
        public var flash: Double

        public init(deviation: Double, strength: Double, flash: Double = 0) {
            self.deviation = deviation
            self.strength = strength
            self.flash = flash
        }
    }
}

extension Picture.Glow {
    public func strength(flash share: Double, adding more: Double = 0) -> Double {
        strength + more + flash * share
    }

    public func applied(to picture: Picture, strength: Double, sparing mask: Picture = .empty) -> Picture {
        picture.glow(deviation: deviation, strength: Float(strength), sparing: mask)
    }

    public func applied(to picture: Picture, sparing mask: Picture = .empty) -> Picture {
        applied(to: picture, strength: strength, sparing: mask)
    }
}
