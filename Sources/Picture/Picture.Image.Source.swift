public import Raster

extension Picture.Image {
    public struct Source: Sendable {
        public let pictures: [Picture]

        let draw: @Sendable (Picture.Renderer) throws(Picture.Renderer.Error) -> Raster<Picture.Pixel>

        let value: @Sendable () -> any Picture.Image.Drawing

        let same: @Sendable (Any) -> Bool

        let digest: Int
        let fraction: @Sendable (Double) -> Source?

        public init<Value: Drawing>(_ drawing: Value) {
            self.pictures = drawing.pictures
            self.draw = { (renderer: Picture.Renderer) throws(Picture.Renderer.Error) -> Raster<Picture.Pixel> in
                try drawing.raster(through: renderer)
            }
            self.value = { drawing }
            self.same = { other in (other as? Value) == drawing }
            self.fraction = { fraction in drawing.drawing(at: fraction).map(Source.init) }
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
        value() as? Value
    }

    public var drawing: any Picture.Image.Drawing {
        value()
    }

    public func drawing(at fraction: Double) -> Self? {
        self.fraction(fraction)
    }

    public func raster(through renderer: Picture.Renderer) throws(Picture.Renderer.Error) -> Raster<Picture.Pixel> {
        try draw(renderer)
    }
}

extension Picture.Image.Source: Hashable {
    public static func == (first: Self, second: Self) -> Bool {
        first.digest == second.digest && first.same(second.value())
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(digest)
    }
}
