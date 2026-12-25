public import Raster

extension Picture.Image {
    public struct Source: Sendable {
        public let pictures: [Picture]

        public let drawing: any Picture.Image.Drawing

        let digest: Int

        public init<Value: Drawing>(_ drawing: Value) {
            self.pictures = drawing.pictures
            self.drawing = drawing
            var hasher = Hasher()
            hasher.combine(ObjectIdentifier(Value.self))
            hasher.combine(drawing)
            self.digest = hasher.finalize()
        }
    }
}

extension Picture.Image.Source {
    public init(_ picture: Picture, in rectangle: Picture.Plane.Rectangle, scale: Double, samples: Cardinal = 1) {
        self.init(Picture.Image.Part(picture, in: rectangle, scale: scale, samples: samples))
    }

    public func drawing<Value: Picture.Image.Drawing>(as type: Value.Type) -> Value? {
        drawing as? Value
    }

    public func drawing(at fraction: Double) -> Self? {
        drawing.source(at: fraction)
    }

    public func raster(through renderer: Picture.Renderer) throws(Picture.Renderer.Error) -> Raster<Picture.Pixel> {
        try drawing.raster(through: renderer)
    }
}

extension Picture.Image.Source: Hashable {
    public static func == (first: Self, second: Self) -> Bool {
        guard first.digest == second.digest else { return false }
        return first.drawing.matches(second)
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(digest)
    }
}

extension Picture.Image.Drawing {
    fileprivate func source(at fraction: Double) -> Picture.Image.Source? {
        drawing(at: fraction).map { Picture.Image.Source($0) }
    }

    fileprivate func matches(_ source: Picture.Image.Source) -> Bool {
        source.drawing as? Self == self
    }
}
