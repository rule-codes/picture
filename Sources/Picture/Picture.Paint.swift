extension Picture {
    public enum Paint: Sendable, Hashable {
        case solid(Color)
        case linear(Linear)
        case radial(Radial)
        case image(Picture.Image)
    }
}

extension Picture.Paint {
    public func pixel(at point: Picture.Plane.Point<2>) -> Picture.Pixel {
        switch self {
        case .solid(let color): color.pixel
        case .linear(let linear): linear.gradient.pixel(at: Float(linear.parameter(at: point)))
        case .radial(let radial): radial.gradient.pixel(at: Float(radial.parameter(at: point)))
        case .image(let image): image.pixel(at: point)
        }
    }
}

extension Picture.Paint {
    public static func falloff(
        _ color: Picture.Color,
        center: Picture.Plane.Point<2>,
        radius: Double,
        core: Double = 0.25
    ) -> Self {
        .radial(Radial(center: center, radius: radius, .falloff(color, core: core)))
    }
}
