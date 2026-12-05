public import Direction

extension Picture {
    /// A region that limits where a group draws.
    public struct Clip: Sendable, Hashable {
        public var path: Picture.Plane.Path
        public var rule: Direction::Direction.Winding.Rule

        public init(_ path: Picture.Plane.Path, rule: Direction::Direction.Winding.Rule = .nonzero) {
            self.path = path
            self.rule = rule
        }
    }
}
