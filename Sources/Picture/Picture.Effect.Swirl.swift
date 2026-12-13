public import Angle
import Numeric
internal import Picture_Shader

extension Picture.Effect {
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
    public func turn(at distance: Double) -> Angle.Radian.Value<Double> {
        guard radius > 0, distance < radius else { return .zero }
        let rest = 1 - distance / radius
        return Angle.Radian.Value(angle.underlying * rest * rest)
    }

    public func source(of point: Picture.Plane.Point<2>) -> Picture.Plane.Point<2> {
        guard let read = Painter.Effect.swirled(point[0] - center[0], point[1] - center[1], radius: radius, angle: angle.underlying) else {
            return point
        }
        return Picture.Plane.Point<2>([center[0] + read.across, center[1] + read.down])
    }
}
