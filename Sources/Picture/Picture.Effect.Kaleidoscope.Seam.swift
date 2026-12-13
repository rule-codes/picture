extension Picture.Effect.Kaleidoscope {
    public struct Seam: Sendable, Hashable {
        public var color: Picture.Color
        public var width: Double

        public init(_ color: Picture.Color, width: Double) {
            self.color = color
            self.width = width
        }
    }
}
