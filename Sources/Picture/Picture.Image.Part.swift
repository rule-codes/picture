public import Raster

extension Picture.Image {
    public struct Part: Sendable, Hashable {
        public let picture: Picture
        public let rectangle: Picture.Plane.Rectangle
        public let scale: Double
        public let samples: Cardinal

        public init(_ picture: Picture, in rectangle: Picture.Plane.Rectangle, scale: Double, samples: Cardinal = 1) {
            self.picture = picture
            self.rectangle = rectangle
            self.scale = scale
            self.samples = samples
        }
    }
}

extension Picture.Image.Part {
    public var placement: Picture.Transform {
        Picture.Transform(rows: [[1 / scale, 0, rectangle.llx.underlying], [0, 1 / scale, rectangle.lly.underlying]])
    }
}

extension Picture.Image.Part: Picture.Image.Drawing {
    public var pictures: [Picture] { [picture] }

    public func drawing(at fraction: Double) -> Self? {
        guard fraction > 0, fraction.isFinite, fraction != 1 else { return nil }
        return Self(picture.drafted(at: fraction), in: rectangle, scale: scale * fraction, samples: samples)
    }

    public func raster(through renderer: Picture.Renderer) throws(Picture.Renderer.Error) -> Raster<Picture.Pixel> {
        let left = rectangle.llx.underlying
        let top = rectangle.lly.underlying
        let across = (rectangle.urx.underlying - left) * scale
        let down = (rectangle.ury.underlying - top) * scale
        let fine = Swift.max(Int(clamping: samples), 1).magnitude
        let limit = UInt(Int32.max)
        guard scale > 0, scale.isFinite, across > 0, down > 0,
            let width = UInt(exactly: across.rounded(.up)), let height = UInt(exactly: down.rounded(.up)),
            case (let wide, false) = width.multipliedReportingOverflow(by: fine), wide < limit,
            case (let tall, false) = height.multipliedReportingOverflow(by: fine), tall < limit
        else { throw .unsupported }
        let zoom = scale * Double(fine)
        let moved = Picture.Transform(rows: [[zoom, 0, -left * zoom], [0, zoom, -top * zoom]])
        var raster = try Raster<Picture.Pixel>(
            width: Cardinal(wide),
            height: Cardinal(tall),
            over: .transparent
        )
        try renderer.render([.group(Picture.Group(picture, transform: moved))], into: &raster)
        if fine > 1 {
            guard
                let reduced = raster.resampled(
                    width: Cardinal(width),
                    height: Cardinal(height),
                    .box,
                    mixing: { (from: Picture.Pixel, to: Picture.Pixel, parameter: Float) in
                        from.interpolated(to: to, at: parameter)
                    }
                )
            else { throw .unsupported }
            raster = reduced
        }
        return raster
    }
}
