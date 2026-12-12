import Numeric
import Standard_Library_Extensions

extension Picture {
    public struct Framing: Sendable, Hashable {
        public var focus: Picture.Plane.Point<2>
        public var center: Picture.Plane.Point<2>
        public var scale: Double

        public init(focus: Picture.Plane.Point<2>, center: Picture.Plane.Point<2>, scale: Double = 1) {
            self.focus = focus
            self.center = center
            self.scale = scale
        }
    }
}

extension Picture.Framing {
    public init(center: Picture.Plane.Point<2>) {
        self.init(focus: center, center: center)
    }

    public var transform: Picture.Transform {
        Picture.Transform(rows: [
            [scale, 0, center[0] - scale * focus[0]],
            [0, scale, center[1] - scale * focus[1]],
        ])
    }

    public func place(of point: Picture.Plane.Point<2>) -> Picture.Plane.Point<2> {
        Picture.Plane.Point<2>([center[0] + scale * (point[0] - focus[0]), center[1] + scale * (point[1] - focus[1])])
    }

    public func callAsFunction(_ picture: Picture) -> Picture.Element {
        .group(Picture.Group(picture, transform: transform))
    }

    public func exposure(_ picture: Picture, since earlier: Self, shutter: Double = 1, _ exposure: Picture.Exposure) -> Picture {
        guard shutter > 0 else { return [self(picture)] }
        let opened = earlier.interpolated(to: self, at: 1 - shutter)
        guard opened != self else { return [self(picture)] }
        switch exposure {
        case .samples(let samples):
            guard samples > .zero else { return [self(picture)] }
            return Picture.exposure(samples: samples) { fraction in
                [opened.interpolated(to: self, at: fraction)(picture)]
            }

        case .bands(let bands):
            guard bands > .zero, let smear = smear(since: opened) else { return [self(picture)] }
            return [.layer(Picture.Layer([opened(picture)], effects: [.zoom(smear)]))]
        }
    }

    public func scaled(by factor: Double, about point: Picture.Plane.Point<2>) -> Self {
        guard factor > 0 else { return self }
        let focus = Picture.Plane.Point<2>([
            point[0] + (self.focus[0] - point[0]) / factor,
            point[1] + (self.focus[1] - point[1]) / factor,
        ])
        return Self(focus: focus, center: center, scale: scale * factor)
    }

    public func interpolated(to other: Self, at share: Double) -> Self {
        guard scale > 0, other.scale > 0 else { return share < 1 ? self : other }
        let logarithm = Double.log(other.scale / scale)
        let travelled = logarithm == 0 ? share : Double.expm1(-share * logarithm) / Double.expm1(-logarithm)
        return Self(
            focus: Picture.Plane.Point<2>([
                focus[0].interpolated(to: other.focus[0], at: travelled),
                focus[1].interpolated(to: other.focus[1], at: travelled),
            ]),
            center: Picture.Plane.Point<2>([
                center[0].interpolated(to: other.center[0], at: share),
                center[1].interpolated(to: other.center[1], at: share),
            ]),
            scale: scale * Double.exp(share * logarithm)
        )
    }

    public func smear(since earlier: Self) -> Picture.Effect.Zoom? {
        guard scale > 0, earlier.scale > 0 else { return nil }
        let ratio = scale / earlier.scale
        guard ratio != 1 else { return nil }
        let now = (x: center[0] - scale * focus[0], y: center[1] - scale * focus[1])
        let then = (x: earlier.center[0] - earlier.scale * earlier.focus[0], y: earlier.center[1] - earlier.scale * earlier.focus[1])
        let still = Picture.Plane.Point<2>([(now.x - ratio * then.x) / (1 - ratio), (now.y - ratio * then.y) / (1 - ratio)])
        return Picture.Effect.Zoom(center: still, amount: 1 - 1 / ratio)
    }
}
