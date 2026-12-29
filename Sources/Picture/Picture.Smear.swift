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
        for index in 0..<6 {
            let (across, down) = (now[index][0] - then[index][0], now[index][1] - then[index][1])
            travel = max(travel, (across * across + down * down).squareRoot())
        }
        var samples: Cardinal = 1
        if length > 0, travel.isFinite, let steps = UInt(exactly: min((travel / length).rounded(.down) + 1, 1e6)) {
            samples = Cardinal(steps)
        }
        self.init(transform: fitted, samples: max(min(samples, most), 1))
    }

    public func callAsFunction(_ image: Picture.Image, in box: Picture.Plane.Rectangle) -> Picture {
        let (left, top, right, bottom) = (box.llx.underlying, box.lly.underlying, box.urx.underlying, box.ury.underlying)
        return Picture.exposure(samples: samples) { fraction in
            let back = Picture.Transform.identity.mixed(to: transform, at: 1 - fraction)
            var moved = image
            moved.placement = Matrix<3, 3, Double>(back).multiplied(by: image.placement)
            func corner(_ x: Double, _ y: Double) -> Picture.Plane.Point<2> {
                let place = back.applied(to: Vector([x, y]))
                return Picture.Plane.Point<2>([place[0], place[1]])
            }
            let path = Picture.Plane.Path(through: [corner(left, top), corner(right, top), corner(right, bottom), corner(left, bottom)])
            return [.fill(path, .image(moved))]
        }
    }
}
