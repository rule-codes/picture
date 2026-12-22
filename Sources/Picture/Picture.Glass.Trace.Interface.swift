public import Vector

extension Picture.Glass.Trace {
    public struct Interface: Hashable, Sendable {
        public var point: Vector<3, Double>
        public var normal: Vector<3, Double>
        public var distance: Double

        public init(point: Vector<3, Double>, normal: Vector<3, Double>, distance: Double) {
            self.point = point
            self.normal = normal
            self.distance = distance
        }
    }
}
