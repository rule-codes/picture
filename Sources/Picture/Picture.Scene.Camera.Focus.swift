extension Picture.Scene.Camera {
    public struct Focus: Sendable, Hashable {
        public var distance: Double
        public var aperture: Double

        public init(distance: Double, aperture: Double) {
            self.distance = distance
            self.aperture = aperture
        }
    }
}

extension Picture.Scene.Camera.Focus {
    public func blur(at distance: Double) -> Double {
        guard distance > 0 else { return 0 }
        return aperture * (distance - self.distance).magnitude / distance
    }
}
