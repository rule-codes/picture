public import Noise
internal import Picture_Shader
public import Threefry

extension Picture.Effect {
    /// Film grain: the plane is cut into square cells `size` wide, and everything in a cell is made lighter or
    /// darker by the cell's own share of `amount`, which the seed alone decides.
    ///
    /// The change is the same for red, green and blue. It is made in the sheet's linear light and scaled by
    /// each pixel's alpha, so a clear sheet stays clear, and a colour between none and its alpha stays between them.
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
    /// The cell that holds a point: its column and row in the grid, whole numbers. It is nil for a grain
    /// whose cells have no size and for a point further than 2⁶² cells from the origin.
    public func cell(at point: Picture.Plane.Point<2>) -> Cell? {
        guard size > 0 else { return nil }
        return noise.cell(at: .init(x: point[0] / size, y: point[1] / size))
    }

    /// The share of `amount` a cell is changed by, from −1 to 1, as `Noise.Grain` draws it.
    public func share(of cell: Cell) -> Double { noise.share(of: cell) }

    /// The share of `amount` the cell that holds a point is changed by, and 0 where no cell does.
    public func share(at point: Picture.Plane.Point<2>) -> Double {
        cell(at: point).map(share(of:)) ?? 0
    }

    /// A pixel of the sheet in a cell of a given share, changed by the grain.
    public func pixel(_ pixel: Picture.Pixel, share: Double) -> Picture.Pixel {
        Noise<2, Float>.Grain.pixel(pixel, change: Float(amount * share))
    }

    /// A pixel of the sheet at a point, changed by the grain there.
    public func pixel(_ pixel: Picture.Pixel, at point: Picture.Plane.Point<2>) -> Picture.Pixel {
        self.pixel(pixel, share: share(at: point))
    }

    private var noise: Noise<2, Double>.Grain { .init(seed: seed) }
}

extension Picture.Effect.Grain {
    /// A cell of the grid: its column and its row, counted from the cell whose corner is the origin.
    public typealias Cell = Point<2, Double>
}
