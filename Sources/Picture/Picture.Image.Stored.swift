extension Picture.Image {
    enum Stored: Sendable {
        case pixels(Held)
        case drawing(Source)
    }
}
