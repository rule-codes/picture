extension Picture {
    public enum Corners: Sendable, Hashable {
        case circular(Double)
        case continuous(Double, exponent: Double)
        case capsule
    }
}

extension Picture.Corners {
    public static let tolerance: Double = 0.05

    public func region(_ rectangle: Picture.Plane.Rectangle) -> Picture.Plane.Region {
        switch self {
        case .circular(let radius): .rectangle(rectangle, radius: radius)
        case .continuous(let radius, let exponent): .superellipse(.init(rectangle, radius: radius, exponent: exponent))
        case .capsule: .capsule(rectangle)
        }
    }

    public func path(_ rectangle: Picture.Plane.Rectangle) -> Picture.Plane.Path {
        switch self {
        case .circular(let radius):
            return Picture.Plane.Path(rectangle, radius: .quantized(radius))

        case .continuous(let radius, let exponent):
            return Picture.Plane.Path(Picture.Plane.Superellipse(rectangle, radius: radius, exponent: exponent), tolerance: .quantized(Self.tolerance))

        case .capsule:
            let tall = (rectangle.ury.underlying - rectangle.lly.underlying).magnitude
            let wide = (rectangle.urx.underlying - rectangle.llx.underlying).magnitude
            return Picture.Plane.Path(rectangle, radius: .quantized(Swift.min(tall, wide) / 2))
        }
    }
}
