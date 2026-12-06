public import Angle
import Numeric
internal import Picture_Shader

extension Picture.Effect {
    /// Everything within `radius` of `center` turned about it, by `angle` at the centre and less farther out,
    /// down to nothing at the radius: a whirlpool.
    public struct Swirl: Sendable, Hashable {
        public var center: Picture.Plane.Point<2>
        public var radius: Double
        public var angle: Angle.Radian.Value<Double>

        public init(center: Picture.Plane.Point<2>, radius: Double, angle: Angle.Radian.Value<Double>) {
            self.center = center
            self.radius = radius
            self.angle = angle
        }
    }
}

extension Picture.Effect.Swirl {
    /// How far a point at a distance from the centre is turned: `angle` times the square of what is left
    /// of the radius as a share of it, so the turn falls to nothing at the radius with no kink.
    public func turn(at distance: Double) -> Angle.Radian.Value<Double> {
        guard radius > 0, distance < radius else { return .zero }
        let rest = 1 - distance / radius
        return Angle.Radian.Value(angle.underlying * rest * rest)
    }

    /// The point of the sheet read for `point`: the point turned back about the centre by the turn at its distance,
    /// by `Painter.Effect.swirled`.
    public func source(of point: Picture.Plane.Point<2>) -> Picture.Plane.Point<2> {
        guard let read = Painter.Effect.swirled(point[0] - center[0], point[1] - center[1], radius: radius, angle: angle.underlying) else {
            return point
        }
        return Picture.Plane.Point<2>([center[0] + read.across, center[1] + read.down])
    }
}
