import Bottosson_Oklab
import Standard_Library_Extensions

extension Picture.Glass {
    public struct Adaptation: Sendable, Hashable {
        public var color: Picture.Color

        public var strength: Double

        public init(toward color: Picture.Color, strength: Double) {
            self.color = color
            self.strength = strength
        }
    }
}

extension Picture.Glass.Adaptation {
    static func lightness(of pixel: Picture.Pixel) -> Float {
        guard pixel.alpha > 0 else { return 0 }
        func held(_ value: Float) -> Float { Swift.min(Swift.max(value / pixel.alpha, 0), 1) }
        return Bottosson.Oklab.coordinates(red: held(pixel.color.red), green: held(pixel.color.green), blue: held(pixel.color.blue)).l
    }

    public func pixel(_ pixel: Picture.Pixel) -> Picture.Pixel {
        self.pixel(pixel, target: Self.lightness(of: color.pixel))
    }

    func pixel(_ pixel: Picture.Pixel, target: Float) -> Picture.Pixel {
        var place = (l: Float(0), a: Float(0), b: Float(0))
        if pixel.alpha > 0 {
            func held(_ value: Float) -> Float { Swift.min(Swift.max(value / pixel.alpha, 0), 1) }
            let found = Bottosson.Oklab.coordinates(red: held(pixel.color.red), green: held(pixel.color.green), blue: held(pixel.color.blue))
            place = (found.l, found.a, found.b)
        }
        let share = Float(Swift.min(Swift.max(strength, 0), 1)) * (target - place.l).magnitude
        guard share > 0 else { return pixel }
        let linear = Bottosson.Oklab.linear(l: place.l.interpolated(to: target, at: share), a: place.a, b: place.b)
        func held(_ value: Float) -> Float { Swift.min(Swift.max(value, 0), 1) }
        return Picture.Pixel(
            color: .init(red: held(linear.red) * pixel.alpha, green: held(linear.green) * pixel.alpha, blue: held(linear.blue) * pixel.alpha),
            alpha: pixel.alpha
        )
    }
}
