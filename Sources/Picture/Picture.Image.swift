public import Matrix
public import Raster

extension Picture {
    public struct Image: Sendable {
        var stored: Stored

        public var placement: Matrix<3, 3, Double>
        public var sampling: Raster<Picture.Pixel>.Sampling
        public var edge: Raster<Picture.Pixel>.Edge

        public init(
            _ raster: Raster<Picture.Pixel>,
            placement: Matrix<3, 3, Double> = .identity,
            sampling: Raster<Picture.Pixel>.Sampling = .bilinear,
            edge: Raster<Picture.Pixel>.Edge = .constant(.transparent)
        ) {
            self.stored = .pixels(Held(raster))
            self.placement = placement
            self.sampling = sampling
            self.edge = edge
        }
    }
}

extension Picture.Image {
    public var content: Content {
        get {
            switch stored {
            case .pixels(let held): .pixels(held.raster)
            case .drawing(let source): .drawing(source)
            }
        }
        set {
            switch newValue {
            case .pixels(let raster): stored = .pixels(Held(raster))
            case .drawing(let source): stored = .drawing(source)
            }
        }
    }

    public init(
        _ drawing: some Drawing,
        placement: Matrix<3, 3, Double>,
        sampling: Raster<Picture.Pixel>.Sampling = .bilinear,
        edge: Raster<Picture.Pixel>.Edge = .constant(.transparent)
    ) {
        self.init(Raster(width: .zero, height: .zero, repeating: .transparent), placement: placement, sampling: sampling, edge: edge)
        self.stored = .drawing(Source(drawing))
    }

    public init(
        _ drawing: some Drawing,
        placement: Picture.Transform,
        sampling: Raster<Picture.Pixel>.Sampling = .bilinear,
        edge: Raster<Picture.Pixel>.Edge = .constant(.transparent)
    ) {
        self.init(drawing, placement: Matrix<3, 3, Double>(placement), sampling: sampling, edge: edge)
    }
}

extension Picture.Image: Hashable {
    public static func == (first: Self, second: Self) -> Bool {
        guard first.placement == second.placement, first.sampling == second.sampling, first.edge == second.edge else { return false }
        switch (first.stored, second.stored) {
        case (.pixels(let a), .pixels(let b)): return a.hash == b.hash && a.raster == b.raster
        case (.drawing(let a), .drawing(let b)): return a == b
        default: return false
        }
    }

    public func hash(into hasher: inout Hasher) {
        switch stored {
        case .pixels(let held):
            hasher.combine(0)
            hasher.combine(held.hash)

        case .drawing(let source):
            hasher.combine(1)
            hasher.combine(source)
        }
        hasher.combine(placement)
        hasher.combine(sampling)
        hasher.combine(edge)
    }
}

extension Picture.Image {
    public init(
        _ raster: Raster<Picture.Pixel>,
        placement: Picture.Transform,
        sampling: Raster<Picture.Pixel>.Sampling = .bilinear,
        edge: Raster<Picture.Pixel>.Edge = .constant(.transparent)
    ) {
        self.init(raster, placement: Matrix<3, 3, Double>(placement), sampling: sampling, edge: edge)
    }

    public func pixel(at point: Picture.Plane.Point<2>) -> Picture.Pixel {
        Sampler(self).pixel(at: point)
    }
}

extension Picture.Image {
    public init(
        _ picture: Picture,
        in rectangle: Picture.Plane.Rectangle,
        scale: Double,
        samples: Cardinal = 1,
        sampling: Raster<Picture.Pixel>.Sampling = .bilinear,
        edge: Raster<Picture.Pixel>.Edge = .constant(.transparent)
    ) {
        let part = Part(picture, in: rectangle, scale: scale, samples: samples)
        self.init(part, placement: part.placement, sampling: sampling, edge: edge)
    }

    public func drawn(through renderer: Picture.Renderer) throws(Picture.Renderer.Error) -> Self {
        guard case .drawing(let source) = stored else { return self }
        var image = self
        image.stored = .pixels(Held(try source.raster(through: renderer)))
        return image
    }

    public init(
        _ picture: borrowing Picture,
        in rectangle: Picture.Plane.Rectangle,
        scale: Double,
        samples: Cardinal = 1,
        sampling: Raster<Picture.Pixel>.Sampling = .bilinear,
        edge: Raster<Picture.Pixel>.Edge = .constant(.transparent),
        through renderer: Picture.Renderer
    ) throws(Picture.Renderer.Error) {
        let part = Part(copy picture, in: rectangle, scale: scale, samples: samples)
        self.init(try part.raster(through: renderer), placement: part.placement, sampling: sampling, edge: edge)
    }
}

extension Picture.Image {
    public func drafted(at fraction: Double) -> Self {
        guard case .drawing(let source) = content, let smaller = source.drawing(at: fraction) else { return self }
        var drafted = self
        drafted.content = .drawing(smaller)
        drafted.placement = placement.multiplied(by: Matrix<3, 3, Double>(Picture.Transform(rows: [[1 / fraction, 0, 0], [0, 1 / fraction, 0]])))
        return drafted
    }
}

extension Picture.Image {
    package func holding(_ raster: Raster<Picture.Pixel>, hash: Int? = nil) -> Self {
        var image = self
        image.stored = .pixels(hash.map { Held(raster, hash: $0) } ?? Held(raster))
        return image
    }
}
