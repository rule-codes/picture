public import Angle
public import Point

extension Picture.Scene.Camera {
    /// An eye on a sphere around a target, by its distance and its angles, so that a way between two orbits swings
    /// round the target where a way between their poses would cut across it.
    public struct Orbit: Sendable, Hashable {
        /// What the eye looks at.
        public var target: Point::Point<3, Double>

        /// How far from the target the eye stands.
        public var distance: Double

        /// How far round the target, how far over it, and how far about its line of sight the eye is turned, as
        /// `Pose.init(around:distance:yaw:pitch:roll:)` turns it.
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
    /// The orbit a share of the way to another, every one of its measures going straight: the angles by their
    /// numbers, so a turn of more than half a circle goes the long way it is written.
    public func interpolated(to other: Self, at share: Double) -> Self {
        func angle(_ start: Angle.Radian.Value<Double>, _ end: Angle.Radian.Value<Double>) -> Angle.Radian.Value<Double> {
            Angle.Radian.Value(start.underlying + (end.underlying - start.underlying) * share)
        }
        return Self(
            around: target.interpolated(to: other.target, at: share),
            distance: distance + (other.distance - distance) * share,
            yaw: angle(yaw, other.yaw),
            pitch: angle(pitch, other.pitch),
            roll: angle(roll, other.roll)
        )
    }
}

extension Picture.Scene.Camera.Pose {
    /// Where an orbit's eye stands and which way it is turned.
    public init(_ orbit: Picture.Scene.Camera.Orbit) {
        self.init(around: orbit.target, distance: orbit.distance, yaw: orbit.yaw, pitch: orbit.pitch, roll: orbit.roll)
    }
}
