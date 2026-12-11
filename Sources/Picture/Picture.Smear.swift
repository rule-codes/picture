public import Cardinal
public import Vector

extension Picture {
    @frozen public struct Smear: Sendable, Hashable {
        public var transform: Picture.Transform

        public var samples: Cardinal

        public init(transform: Picture.Transform = .identity, samples: Cardinal = 1) {
            self.transform = transform
            self.samples = samples
        }
    }
}

extension Picture.Smear {
    public init(
        from then: InlineArray<6, Vector<2, Double>>,
        to now: InlineArray<6, Vector<2, Double>>,
        length: Double,
        most: Cardinal
    ) {
        let fitted: Picture.Transform
        do throws(Picture.Transform.Error) {
            fitted = try Picture.Transform(fitting: now, onto: then)
        } catch {
            self.init()
            return
        }
        var travel = 0.0
        for index in now.indices {
            let (across, down) = (now[index][0] - then[index][0], now[index][1] - then[index][1])
            travel = max(travel, (across * across + down * down).squareRoot())
        }
        let samples = length > 0 && travel.isFinite ? (travel / length).rounded(.down) + 1 : 1
        self.init(transform: fitted, samples: max(min(Cardinal(UInt(min(samples, 1e6))), most), 1))
    }

    public func callAsFunction(_ image: Picture.Image, in box: Picture.Plane.Rectangle) -> Picture {
        let (left, top, right, bottom) = (box.llx.underlying, box.lly.underlying, box.urx.underlying, box.ury.underlying)
        let corners = [(left, top), (right, top), (right, bottom), (left, bottom)]
        return Picture.exposure(samples: samples) { fraction in
            let back = Picture.Transform.identity.mixed(to: transform, at: 1 - fraction)
            var moved = image
            moved.placement = Matrix<3, 3, Double>(back).multiplied(by: image.placement)
            let outline = corners.map { back.applied(to: Vector([$0.0, $0.1])) }.map { Picture.Plane.Point<2>([$0[0], $0[1]]) }
            let path: Picture.Plane.Path
            do throws(Picture.Plane.Polygon.Error) {
                path = Picture.Plane.Path([try Picture.Plane.Polygon(vertices: outline)])
            } catch {
                return []
            }
            return [.fill(path, .image(moved))]
        }
    }
}
