public import Bottosson_Oklab
import Color
import IEC
import IEC_61966_2_1
public import Pixel
import Standard_Library_Extensions
public import Vector
public import W3C_Compositing

extension Picture {
    public struct Color: Sendable, Hashable {
        public var red: Float
        public var green: Float
        public var blue: Float
        public var alpha: Float

        public init(red: Float, green: Float, blue: Float, alpha: Float = 1) {
            self.red = red
            self.green = green
            self.blue = blue
            self.alpha = alpha
        }
    }
}

extension Picture.Color {
    public static var black: Self { Self(red: 0, green: 0, blue: 0) }

    public static var white: Self { Self(red: 1, green: 1, blue: 1) }

    public static var clear: Self { Self(red: 0, green: 0, blue: 0, alpha: 0) }

    public init(gray: Float, alpha: Float = 1) {
        self.init(red: gray, green: gray, blue: gray, alpha: alpha)
    }

    public var linear: W3C.Compositing.Straight<Float> {
        W3C.Compositing.Straight(
            color: W3C.Compositing.Color(
                red: IEC.`61966`.`2`.`1`.SRGB.TransferFunction.linear(red),
                green: IEC.`61966`.`2`.`1`.SRGB.TransferFunction.linear(green),
                blue: IEC.`61966`.`2`.`1`.SRGB.TransferFunction.linear(blue)
            ),
            alpha: alpha
        )
    }

    public var pixel: Picture.Pixel {
        W3C.Compositing.Premultiplied(linear)
    }

    public init(_ pixel: Picture.Pixel) {
        guard pixel.alpha > 0 else {
            self = .clear
            return
        }
        self.init(
            red: IEC.`61966`.`2`.`1`.SRGB.TransferFunction.encoded(pixel.color.red / pixel.alpha),
            green: IEC.`61966`.`2`.`1`.SRGB.TransferFunction.encoded(pixel.color.green / pixel.alpha),
            blue: IEC.`61966`.`2`.`1`.SRGB.TransferFunction.encoded(pixel.color.blue / pixel.alpha),
            alpha: pixel.alpha
        )
    }
}

extension Picture.Color {
    public var oklab: Bottosson.Oklab {
        .init(IEC.`61966`.`2`.`1`.SRGB(r: Double(red), g: Double(green), b: Double(blue)).canonical())
    }

    public init(_ oklab: Bottosson.Oklab, alpha: Float = 1) {
        let written = IEC.`61966`.`2`.`1`.SRGB(oklab.canonical())
        self.init(red: Float(written.r), green: Float(written.g), blue: Float(written.b), alpha: alpha)
    }

    public func interpolated(inOklabTo other: Self, at share: Double) -> Self {
        let (from, to) = (oklab, other.oklab)
        let place = Bottosson.Oklab(
            l: from.l.interpolated(to: to.l, at: share),
            a: from.a.interpolated(to: to.a, at: share),
            b: from.b.interpolated(to: to.b, at: share)
        )
        return Self(place, alpha: alpha.interpolated(to: other.alpha, at: Float(share)))
    }
}

extension Picture.Color {
    public init(hex value: UInt32, alpha: Float = 1) {
        let written = IEC.`61966`.`2`.`1`.SRGB(
            r255: Int((value >> 16) & 0xFF),
            g255: Int((value >> 8) & 0xFF),
            b255: Int(value & 0xFF)
        )
        self.init(red: Float(written.r), green: Float(written.g), blue: Float(written.b), alpha: alpha)
    }

    public init?(hex string: String, alpha: Float = 1) {
        guard let written = IEC.`61966`.`2`.`1`.SRGB(hex: string) else { return nil }
        self.init(red: Float(written.r), green: Float(written.g), blue: Float(written.b), alpha: alpha)
    }

    public func with(alpha: Float) -> Self {
        Self(red: red, green: green, blue: blue, alpha: alpha)
    }

    public func faded(by opacity: Float) -> Self {
        with(alpha: alpha * opacity)
    }

    public func scaled(by factor: Float) -> Self {
        let light = linear.color
        return Self(
            red: IEC.`61966`.`2`.`1`.SRGB.TransferFunction.encoded(light.red * factor),
            green: IEC.`61966`.`2`.`1`.SRGB.TransferFunction.encoded(light.green * factor),
            blue: IEC.`61966`.`2`.`1`.SRGB.TransferFunction.encoded(light.blue * factor),
            alpha: alpha
        )
    }

    public func interpolated(inSRGBTo other: Self, at share: Double) -> Self {
        let share = Float(Swift.min(Swift.max(share, 0), 1))
        return Self(
            red: red.interpolated(to: other.red, at: share),
            green: green.interpolated(to: other.green, at: share),
            blue: blue.interpolated(to: other.blue, at: share),
            alpha: alpha.interpolated(to: other.alpha, at: share)
        )
    }
}

extension Picture.Color {
    public func radiance(_ strength: Double = 1) -> Vector<3, Double> {
        let light = linear
        return Vector([Double(light.color.red) * strength, Double(light.color.green) * strength, Double(light.color.blue) * strength])
    }
}

extension Picture.Color {
    public init(_ pixel: Pixel::Pixel.BGRA) {
        guard pixel.alpha > 0 else {
            self = .clear
            return
        }
        let alpha = Float(pixel.alpha)
        self.init(red: Float(pixel.red) / alpha, green: Float(pixel.green) / alpha, blue: Float(pixel.blue) / alpha, alpha: alpha / 255)
    }
}
