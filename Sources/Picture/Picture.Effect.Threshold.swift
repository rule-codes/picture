extension Picture.Effect {
    public struct Threshold: Sendable, Hashable {
        public var level: Float
        public var knee: Float

        public init(level: Float = 0.5, knee: Float = 0.5) {
            self.level = level
            self.knee = knee
        }
    }
}

extension Picture.Effect.Threshold {
    public func kept(_ brightness: Float) -> Float {
        let above = brightness - level
        guard above > 0 else { return 0 }
        guard knee > 0, above < knee else { return above - Swift.max(knee, 0) / 2 }
        return above * above / (2 * knee)
    }

    public func pixel(_ pixel: Picture.Pixel) -> Picture.Pixel {
        let brightness = Swift.max(pixel.color.red, pixel.color.green, pixel.color.blue)
        guard brightness > 0 else { return .transparent }
        let share = Swift.min(kept(brightness) / brightness, 1)
        guard share > 0 else { return .transparent }
        return Picture.Pixel(
            color: .init(red: pixel.color.red * share, green: pixel.color.green * share, blue: pixel.color.blue * share),
            alpha: pixel.alpha * share
        )
    }
}
