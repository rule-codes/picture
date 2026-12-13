extension Picture {
    public enum Effect: Sendable, Hashable {
        case blur(Blur)

        case zoom(Zoom)

        case chromatic(Chromatic)

        case pixelation(Pixelation)

        case kaleidoscope(Kaleidoscope)

        case displacement(Displacement)

        case swirl(Swirl)

        case grain(Grain)

        case threshold(Threshold)
    }
}
