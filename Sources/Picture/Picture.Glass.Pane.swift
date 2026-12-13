import Numeric
public import Vector

extension Picture.Glass {
    public struct Pane: Sendable, Hashable {
        public var region: Picture.Plane.Region

        public var glass: Picture.Glass

        public var thickness: Double

        public var boundary: Double

        public var profile: Double

        public var distance: Double

        public var shadows: [Picture.Glass.Shadow]

        public init(
            _ region: Picture.Plane.Region,
            glass: Picture.Glass,
            thickness: Double = 24,
            boundary: Double = 24,
            profile: Double = 3,
            distance: Double = 1,
            shadows: [Picture.Glass.Shadow] = []
        ) {
            self.region = region
            self.glass = glass
            self.thickness = thickness
            self.boundary = boundary
            self.profile = profile
            self.distance = distance
            self.shadows = shadows
        }
    }
}

extension Picture.Glass.Pane {
    public func height(at inward: Double) -> Double {
        Picture.Plane.Superellipse.height(inward, thickness: thickness, rim: boundary, exponent: profile)
    }

    public func slope(at inward: Double) -> Double {
        Picture.Plane.Superellipse.slope(inward, thickness: thickness, rim: boundary, exponent: profile)
    }

    public func normal(at point: Picture.Plane.Point<2>) -> Vector<3, Double> {
        normal(for: region.sample(at: point))
    }

    public func normal(for sample: Picture.Plane.Region.Sample) -> Vector<3, Double> {
        Picture.Plane.Superellipse.normal(slope: slope(at: -sample.distance), sample.gradient[0], sample.gradient[1])
    }

    public func passage(at point: Picture.Plane.Point<2>) -> Passage {
        Passage(through: self, at: point, for: region.sample(at: point))
    }
}
