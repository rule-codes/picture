public import Angle
public import Point
import Standard_Library_Extensions

extension Picture.Scene.Camera {
    public struct Orbit: Sendable, Hashable {
        public var target: Point::Point<3, Double>

        public var distance: Double

        public var yaw: Angle.Radian.Value<Double>
        public var pitch: Angle.Radian.Value<Double>
        public var roll: Angle.Radian.Value<Double>

        public init(
            around target: Point::Point<3, Double>,
            distance: Double,
            yaw: Angle.Radian.Value<Double> = .zero,
            pitch: Angle.Radian.Value<Double> = .zero,
            roll: Angle.Radian.Value<Double> = .zero
        ) {
            self.target = target
            self.distance = distance
            self.yaw = yaw
            self.pitch = pitch
            self.roll = roll
        }
    }
}

extension Picture.Scene.Camera.Orbit {
    public func interpolated(to other: Self, at share: Double) -> Self {
        func angle(_ start: Angle.Radian.Value<Double>, _ end: Angle.Radian.Value<Double>) -> Angle.Radian.Value<Double> {
            Angle.Radian.Value(start.underlying.interpolated(to: end.underlying, at: share))
        }
        return Self(
            around: target.interpolated(to: other.target, at: share),
            distance: distance.interpolated(to: other.distance, at: share),
            yaw: angle(yaw, other.yaw),
            pitch: angle(pitch, other.pitch),
            roll: angle(roll, other.roll)
        )
    }
}

extension Picture.Scene.Camera.Pose {
    public init(_ orbit: Picture.Scene.Camera.Orbit) {
        self.init(around: orbit.target, distance: orbit.distance, yaw: orbit.yaw, pitch: orbit.pitch, roll: orbit.roll)
    }
}
