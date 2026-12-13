extension Picture.Plate {
    public struct Edge: Sendable, Hashable {
        public var color: Picture.Color

        public var pen: Double

        public init(color: Picture.Color, pen: Double) {
            self.color = color
            self.pen = pen
        }
    }
}
