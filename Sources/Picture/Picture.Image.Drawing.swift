extension Picture.Image {
    public protocol Drawing: Sendable, Hashable {
        var pictures: [Picture] { get }

        func raster(through renderer: Picture.Renderer) throws(Picture.Renderer.Error) -> Raster<Picture.Pixel>

        func drawing(at fraction: Double) -> Self?
    }
}

extension Picture.Image.Drawing {
    public var pictures: [Picture] { [] }

    public func drawing(at fraction: Double) -> Self? { nil }
}
