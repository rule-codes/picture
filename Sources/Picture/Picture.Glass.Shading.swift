import Numeric
public import Vector

extension Picture.Glass {
    public struct Shading: Hashable, Sendable {
        package let tint: Picture.Pixel
        package let gain: Float
        package let saturation: Float
        package let adaptation: Picture.Glass.Adaptation?
        package let target: Float
        package let through: Double
        package let studio: Picture.Studio
    }
}

extension Picture.Glass.Shading {
    public init(_ glass: Picture.Glass, studio: Picture.Studio = .dark) {
        let tint = glass.tint.pixel
        self.init(
            tint: tint,
            gain: Float(glass.gain),
            saturation: Float(glass.saturation),
            adaptation: glass.adaptation,
            target: glass.adaptation.map { Picture.Glass.Adaptation.lightness(of: $0.color.pixel) } ?? 0,
            through: Double.log(Double(1 - tint.alpha)),
            studio: studio
        )
    }
}

extension Picture.Glass.Shading {
    public func pixel(over behind: Picture.Pixel) -> Picture.Pixel {
        tint.composited(over: adapted(behind))
    }

    public func adapted(_ read: Picture.Pixel) -> Picture.Pixel {
        let pixel = Picture.Glass.saturated(read, by: saturation, gain: gain)
        guard let adaptation, adaptation.strength > 0 else { return pixel }
        return adaptation.pixel(pixel, target: target)
    }

    public func coated(_ pixel: Picture.Pixel, through length: Double) -> Picture.Pixel {
        guard tint.alpha > 0, length > 0 else { return pixel }
        let taken = tint.alpha < 1 ? 1 - Float(Double.exp(length * through)) : 1
        return tint.composited(over: pixel, coverage: taken / tint.alpha)
    }

    public func mirrored(toward direction: Vector<3, Double>, spread: Double = 0) -> Picture.Pixel {
        let radiance = studio.radiance(toward: direction, spread: spread)
        return Picture.Pixel(color: .init(red: Float(radiance[0]), green: Float(radiance[1]), blue: Float(radiance[2])), alpha: 1)
    }

    public static func held(_ pixel: Picture.Pixel) -> Picture.Pixel {
        let alpha = Swift.min(Swift.max(pixel.alpha, 0), 1)
        func hold(_ value: Float) -> Float { Swift.min(Swift.max(value, 0), alpha) }
        return Picture.Pixel(color: .init(red: hold(pixel.color.red), green: hold(pixel.color.green), blue: hold(pixel.color.blue)), alpha: alpha)
    }
}
