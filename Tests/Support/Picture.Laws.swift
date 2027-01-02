public import Picture
#if Coder
    public import Picture_Coder
    internal import Byte_Test_Support
#endif
#if Drawing
    public import Picture_Drawing
#endif

extension Picture {
    public enum Laws {}
}

extension Picture.Laws {
    public static func draws<Source: Picture.Image.Drawing>(
        _ drawing: Source,
        through renderer: Picture.Renderer
    ) throws(Picture.Renderer.Error) -> Bool {
        let copy = drawing
        let first = try drawing.raster(through: renderer)
        let second = try copy.raster(through: renderer)
        return first == second && drawing == copy && drawing.pictures == copy.pictures
    }

    public static func encodes(
        _ renderer: Picture.Renderer,
        _ picture: Picture,
        over raster: Raster<Picture.Pixel>
    ) throws(Picture.Renderer.Error) -> Bool {
        var drawn = raster
        try renderer.render(picture, into: &drawn)
        return try renderer.encode(picture, raster) == drawn.map { Pixel::Pixel.BGRA($0) }
    }
}

#if Coder
    extension Picture.Laws {
        public static func writes<Value: Picture.Coder.Coded & Equatable>(
            _ value: Value
        ) throws(Picture.Coder.Error) -> Bool {
            let coder = Value.coder
            var bytes: [Byte] = []
            try coder.serialize(value, into: &bytes)
            var rest = ArraySlice(bytes)
            let read = try coder.parse(&rest)
            return read == value && rest.isEmpty
        }

        public static func reads<Source: Picture.Coder.Drawing>(
            _ drawing: Source,
            in path: Picture.Plane.Path
        ) throws(Picture.Coder.Error) -> Bool {
            let picture: Picture = [.fill(path, .image(Picture.Image(drawing, placement: .identity as Picture.Transform)))]
            return try Picture(bytes: picture.bytes(), drawings: Source.self) == picture
        }
    }
#endif

#if Drawing
    extension Picture.Laws {
        public static func frames(
            _ drawing: Picture.Drawing,
            _ picture: Picture,
            width: Cardinal,
            height: Cardinal,
            over background: Picture.Pixel
        ) async throws(Picture.Renderer.Error) -> Bool {
            let working = try await drawing.draw(picture, width: width, height: height, over: background, as: .working)
            let encoded = try await drawing.draw(picture, width: width, height: height, over: background, as: .encoded)
            guard case .working(let raster) = working.pixels, case .encoded(let pixels) = encoded.pixels else { return false }
            return raster.width == width && raster.height == height && pixels == raster.map { Pixel::Pixel.BGRA($0) }
        }
    }
#endif
