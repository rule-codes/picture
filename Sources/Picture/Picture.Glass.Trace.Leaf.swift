public import Vector

extension Picture.Glass.Trace {
    public struct Leaf: Hashable, Sendable {
        public var origin: Vector<3, Double>
        public var direction: Vector<3, Double>
        public var weight: Double
        public var length: Double
        public var depth: Int
    }
}
