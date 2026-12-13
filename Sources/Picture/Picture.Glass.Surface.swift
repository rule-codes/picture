extension Picture.Glass {
    public enum Surface: Sendable, Hashable {
        case skin(bend: Double)

        case body(Body)
    }
}
