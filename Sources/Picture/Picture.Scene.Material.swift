extension Picture.Scene {
    public enum Material: Sendable, Hashable {
        case flat(Picture.Color)

        case wireframe(Picture.Color, width: Double)

        case points(Picture.Color, radius: Double)

        case glass(Picture.Glass, distance: Double = 1)

        case shaded(Shade)
    }
}
