extension Picture.Renderer {
    public enum Error: Swift.Error, Sendable, Hashable {
        case absent

        case path(Picture.Plane.Path.Error)

        case drawing(Picture.Image.Failure)

        case device(Device)

        case unsupported
    }
}
