public import Matrix
import Point
import Vector

extension Picture.Image {
    public struct Sampler: Sendable {
        public let image: Picture.Image

        public let inverse: Matrix<3, 3, Double>?

        let affine: Picture.Transform?

        let raster: Raster<Picture.Pixel>
        let entries: InlineArray<9, Double>
        let reads: Bool
        let flat: Bool

        public init(_ image: Picture.Image) {
            self.image = image
            if case .pixels(let held) = image.stored {
                self.raster = held.raster
            } else {
                self.raster = Raster(width: .zero, height: .zero, repeating: .transparent)
            }
            let placement = image.placement
            if placement[2, 0] == 0, placement[2, 1] == 0, placement[2, 2] == 1 {
                let map = Picture.Transform(rows: [
                    [placement[0, 0], placement[0, 1], placement[0, 2]],
                    [placement[1, 0], placement[1, 1], placement[1, 2]],
                ])
                do throws(Matrix<2, 3, Double>.Error) {
                    let inverse = try map.inverted()
                    self.affine = inverse
                    self.inverse = Matrix<3, 3, Double>(inverse)
                } catch {
                    self.affine = nil
                    self.inverse = nil
                }
            } else {
                self.affine = nil
                do throws(Matrix<3, 3, Double>.Error) {
                    self.inverse = try placement.inverted()
                } catch {
                    self.inverse = nil
                }
            }
            self.flat = affine != nil
            if case .pixels = image.stored { self.reads = inverse != nil } else { self.reads = false }
            let matrix = inverse ?? .identity
            var entries = InlineArray<9, Double>(repeating: 0)
            for row in (0..<3) {
                for column in (0..<3) {
                    entries[row * 3 + column] = matrix[Ordinal(UInt(row)), Ordinal(UInt(column))]
                }
            }
            if let affine {
                for row in (0..<2) {
                    for column in (0..<3) {
                        entries[row * 3 + column] = affine[Ordinal(UInt(row)), Ordinal(UInt(column))]
                    }
                }
            }
            self.entries = entries
        }
    }
}

extension Picture.Image.Sampler {
    public func pixel(at point: Picture.Plane.Point<2>) -> Picture.Pixel {
        guard reads else { return .transparent }
        if raster.isEmpty {
            guard case .constant(let pixel) = image.edge else { return .transparent }
            return pixel
        }
        let (x, y) = (point[0], point[1])
        let source: (x: Double, y: Double)
        if flat {
            source = (0 + entries[0] * x + entries[1] * y + entries[2], 0 + entries[3] * x + entries[4] * y + entries[5])
        } else {
            let w = 0 + entries[6] * x + entries[7] * y + entries[8] * 1
            source = ((0 + entries[0] * x + entries[1] * y + entries[2] * 1) / w, (0 + entries[3] * x + entries[4] * y + entries[5] * 1) / w)
        }
        guard source.x.isFinite, source.y.isFinite else { return .transparent }
        return raster.sample(at: Point::Point<2, Double>([source.x, source.y]), image.sampling, edge: image.edge) { from, to, parameter in
            from.interpolated(to: to, at: Float(parameter))
        }
    }
}
