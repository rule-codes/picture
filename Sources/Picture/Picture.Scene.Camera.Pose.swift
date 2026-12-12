public import Angle
public import Matrix
import Numeric
public import Point
import Standard_Library_Extensions
public import Vector

extension Picture.Scene.Camera {
    public struct Pose: Sendable, Hashable {
        public var rotation: Matrix<3, 3, Double>

        public var place: Point::Point<3, Double>

        public init(rotation: Matrix<3, 3, Double>, place: Point::Point<3, Double>) {
            self.rotation = rotation
            self.place = place
        }
    }
}

extension Picture.Scene.Camera.Pose {
    public init?(_ view: Matrix<4, 4, Double>) {
        guard let rigid = Matrix<4, 4, Double>.Rigid(view, within: 1e-6) else { return nil }
        let place = rigid.inverse.translation
        self.init(rotation: rigid.rotation, place: Point::Point([place[0], place[1], place[2]]))
    }

    public init(at place: Point::Point<3, Double>, yaw: Angle.Radian.Value<Double> = .zero, pitch: Angle.Radian.Value<Double> = .zero, roll: Angle.Radian.Value<Double> = .zero) {
        let turn = Matrix<4, 4, Double>.rotation(aboutZ: -roll.underlying)
            .multiplied(by: .rotation(aboutX: -pitch.underlying))
            .multiplied(by: .rotation(aboutY: -yaw.underlying))
        self.init(rotation: Matrix<3, 3, Double>(rows: InlineArray { row in InlineArray { column in turn.rows[row][column] } }), place: place)
    }

    public init(
        around target: Point::Point<3, Double>,
        distance: Double,
        yaw: Angle.Radian.Value<Double> = .zero,
        pitch: Angle.Radian.Value<Double> = .zero,
        roll: Angle.Radian.Value<Double> = .zero
    ) {
        let (across, along) = (yaw.underlying, pitch.underlying)
        let back = (x: Double.sin(across) * Double.cos(along), y: -Double.sin(along), z: Double.cos(across) * Double.cos(along))
        let place = Point::Point<3, Double>([target[0] + distance * back.x, target[1] + distance * back.y, target[2] + distance * back.z])
        self.init(at: place, yaw: yaw, pitch: pitch, roll: roll)
    }

    public init(
        at place: Point::Point<3, Double>,
        looking target: Point::Point<3, Double>,
        up: Vector<3, Double> = Vector([0, 1, 0])
    ) throws(Matrix<4, 4, Double>.Error) {
        let view = try Matrix<4, 4, Double>.looking(
            at: Vector([target[0], target[1], target[2]]),
            from: Vector([place[0], place[1], place[2]]),
            up: up
        )
        self.init(rotation: Matrix<3, 3, Double>(rows: InlineArray { row in InlineArray { column in view.rows[row][column] } }), place: place)
    }
}

extension Picture.Scene.Camera.Pose {
    public var view: Matrix<4, 4, Double> {
        Matrix<4, 4, Double>(linear: rotation).multiplied(by: .translation(Vector([-place[0], -place[1], -place[2]])))
    }

    public var direction: Vector<3, Double> {
        Vector([-rotation[2, 0], -rotation[2, 1], -rotation[2, 2]])
    }

    public var up: Vector<3, Double> {
        Vector([rotation[1, 0], rotation[1, 1], rotation[1, 2]])
    }
}

extension Picture.Scene.Camera.Pose {
    public func interpolated(to other: Self, at share: Double) -> Self {
        if share == 0 { return self }
        if share == 1 { return other }
        guard let start = Self.motion(of: self), let end = Self.motion(of: other) else {
            return Self(
                rotation: Matrix<3, 3, Double>(
                    rows: InlineArray { row in
                        InlineArray { column in rotation.rows[row][column].interpolated(to: other.rotation.rows[row][column], at: share) }
                    }
                ),
                place: place.interpolated(to: other.place, at: share)
            )
        }
        let mixed = start.interpolated(to: end, at: share)
        return Self(rotation: mixed.rotation.transposed, place: Point::Point([mixed.translation[0], mixed.translation[1], mixed.translation[2]]))
    }

    static func motion(of pose: Self) -> Matrix<4, 4, Double>.Rigid? {
        Matrix<4, 4, Double>.Rigid(
            rotation: pose.rotation.transposed,
            translation: Vector([pose.place[0], pose.place[1], pose.place[2]]),
            within: 1e-6
        )
    }
}
