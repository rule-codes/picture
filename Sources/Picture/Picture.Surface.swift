extension Picture {
    public enum Surface: Sendable, Hashable {
        case fill(Picture.Color)

        case frosted(deviation: Double, coat: Picture.Color)

        case glass(
            Picture.Glass,
            thickness: Double,
            boundary: Double,
            distance: Double = 1,
            shadows: [Picture.Glass.Shadow] = []
        )
    }
}

extension Picture.Surface {
    public func elements(_ rectangle: Picture.Plane.Rectangle, corners: Picture.Corners) -> [Picture.Element] {
        switch self {
        case .fill(let color):
            return color.alpha > 0 ? [.fill(corners.path(rectangle), .solid(color))] : []

        case .frosted(let deviation, let coat):
            let glass = Picture.Glass(tint: coat, frost: deviation)
            return [.pane(Picture.Glass.Pane(corners.region(rectangle), glass: glass, thickness: 0, boundary: 0))]

        case .glass(let glass, let thickness, let boundary, let distance, let shadows):
            let region = corners.region(rectangle)
            return [
                .pane(
                    Picture.Glass.Pane(
                        region,
                        glass: glass,
                        thickness: thickness,
                        boundary: boundary,
                        distance: distance,
                        shadows: shadows
                    )
                )
            ]
        }
    }
}
