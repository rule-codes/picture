extension Picture.Scene.Camera {
    public struct Sight: Sendable, Hashable {
        public var position: Picture.Scene.Position
        public var distance: Double
        public var ahead: Bool
        public var blur: Double

        public init(position: Picture.Scene.Position, distance: Double, ahead: Bool, blur: Double = 0) {
            self.position = position
            self.distance = distance
            self.ahead = ahead
            self.blur = blur
        }
    }
}
