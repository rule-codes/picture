import Color
public import Vector

extension Picture {
    public struct Glass: Sendable, Hashable {
        public var surface: Surface

        public var tint: Picture.Color

        public var frost: Double

        public var gain: Double

        public var saturation: Double

        public var adaptation: Adaptation?

        public init(
            _ surface: Surface = .skin(bend: 0),
            tint: Picture.Color = .clear,
            frost: Double = 0,
            gain: Double = 1,
            saturation: Double = 1,
            adaptation: Adaptation? = nil
        ) {
            self.surface = surface
            self.tint = tint
            self.frost = frost
            self.gain = gain
            self.saturation = saturation
            self.adaptation = adaptation
        }
    }
}

extension Picture.Glass {
    public var body: Body? {
        guard case .body(let body) = surface else { return nil }
        return body
    }

    public func offset(for normal: Vector<3, Double>) -> Vector<2, Double> {
        guard case .skin(let bend) = surface else { return .zero }
        return Vector([bend * normal[0], -bend * normal[1]])
    }
}

extension Picture.Glass {
    public static func saturated(_ pixel: Picture.Pixel, by factor: Float, gain: Float = 1) -> Picture.Pixel {
        guard factor != 1 || gain != 1 else { return pixel }
        let c = pixel.color
        let luminance = Color::Color.luminance(red: c.red, green: c.green, blue: c.blue)
        func moved(_ value: Float) -> Float { Swift.min(Swift.max(gain * (luminance + (value - luminance) * factor), 0), Swift.max(pixel.alpha, 0)) }
        return Picture.Pixel(color: .init(red: moved(c.red), green: moved(c.green), blue: moved(c.blue)), alpha: pixel.alpha)
    }
}

extension Picture.Glass {
    public static func frosting(facing normal: Vector<3, Double>) -> Double {
        let z = Swift.min(Swift.max(normal[2].magnitude, 0), 1)
        return z.squareRoot()
    }
}
