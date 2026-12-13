public import Direction

extension Picture.Shape {
    public struct Fill: Sendable, Hashable {
        public var paint: Picture.Paint
        public var rule: Direction::Direction.Winding.Rule

        public init(_ paint: Picture.Paint, rule: Direction::Direction.Winding.Rule = .nonzero) {
            self.paint = paint
            self.rule = rule
        }
    }
}
