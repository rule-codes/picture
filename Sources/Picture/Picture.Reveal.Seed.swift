import Numeric

extension Picture.Reveal {
    /// One seed: an ellipse about a centre, grown to `size` times its radii.
    public struct Seed: Sendable, Hashable {
        public var center: Picture.Plane.Point<2>
        public var rx: Double
        public var ry: Double
        public var size: Double

        public init(_ center: Picture.Plane.Point<2>, rx: Double, ry: Double, size: Double) {
            self.center = center
            self.rx = rx
            self.ry = ry
            self.size = size
        }
    }
}
