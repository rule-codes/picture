public import Noise
internal import Picture_Shader
public import Threefry

extension Picture.Effect {
    public struct Grain: Sendable, Hashable {
        public var seed: Threefry.Key
        public var amount: Double
        public var size: Double

        public init(seed: Threefry.Key, amount: Double, size: Double = 1) {
            self.seed = seed
            self.amount = amount
            self.size = size
        }
    }
}

extension Picture.Effect.Grain {
    public func cell(at point: Picture.Plane.Point<2>) -> Cell? {
        guard size > 0 else { return nil }
        return noise.cell(at: .init(x: point[0] / size, y: point[1] / size))
    }

    public func share(of cell: Cell) -> Double { noise.share(of: cell) }

    public func share(at point: Picture.Plane.Point<2>) -> Double {
        cell(at: point).map(share(of:)) ?? 0
    }

    public func pixel(_ pixel: Picture.Pixel, share: Double) -> Picture.Pixel {
        Noise<2, Float>.Grain.pixel(pixel, change: Float(amount * share))
    }

    public func pixel(_ pixel: Picture.Pixel, at point: Picture.Plane.Point<2>) -> Picture.Pixel {
        self.pixel(pixel, share: share(at: point))
    }

    private var noise: Noise<2, Double>.Grain { .init(seed: seed) }
}

extension Picture.Effect.Grain {
    public typealias Cell = Point<2, Double>
}
