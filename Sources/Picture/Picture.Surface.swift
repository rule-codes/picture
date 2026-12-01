extension Picture {
    /// What a rectangle with corners is made of: paint over what is behind it, what is behind it frosted under a
    /// coat, or a pane of glass.
    public enum Surface: Sendable, Hashable {
        /// A colour over what is behind; its alpha is how much of it the surface hides.
        case fill(Picture.Color)

        /// What is behind, blurred by a Gaussian of `deviation`, under a coat of `coat`: a pane of glass with no
        /// body, rim or thickness whose frost is the deviation and whose tint is the coat.
        case frosted(deviation: Double, coat: Picture.Color)

        /// A pane of a glass, `thickness` thick, its top falling to the outline across a rim `rim` wide, the
        /// picture behind standing `distance` below it and casting its `shadows`, as `Picture.Glass.Pane` lays
        /// it; it mirrors the studio of the group it stands in.
        case glass(
            Picture.Glass,
            thickness: Double,
            rim: Double,
            distance: Double = 1,
            shadows: [Picture.Glass.Shadow] = []
        )
    }
}

extension Picture.Surface {
    /// The surface over a rectangle with corners: a fill of the corners' path, or a pane over their region. A
    /// pane reads the picture beneath it wherever it stands, also inside a layer that fades it, so a surface
    /// of glass fades as a fill does. A clear fill draws nothing.
    public func elements(_ rectangle: Picture.Plane.Rectangle, corners: Picture.Corners) -> [Picture.Element] {
        switch self {
        case .fill(let color):
            return color.alpha > 0 ? [.fill(corners.path(rectangle), .solid(color))] : []

        case .frosted(let deviation, let coat):
            let glass = Picture.Glass(tint: coat, frost: deviation)
            return [.pane(Picture.Glass.Pane(corners.region(rectangle), glass: glass, thickness: 0, rim: 0))]

        case .glass(let glass, let thickness, let rim, let distance, let shadows):
            let region = corners.region(rectangle)
            return [
                .pane(
                    Picture.Glass.Pane(
                        region,
                        glass: glass,
                        thickness: thickness,
                        rim: rim,
                        distance: distance,
                        shadows: shadows
                    )
                )
            ]
        }
    }
}
