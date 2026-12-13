public import Angle
public import Matrix
import Numeric
import Vector

extension Picture.Transform {
    public static func translation(x: Double, y: Double) -> Self {
        .translation(Vector([x, y]))
    }

    public static func scale(_ factor: Double, about point: Picture.Plane.Point<2>) -> Self {
        .scale(factor, about: Vector([point[0], point[1]]))
    }

    public static func rotation(_ angle: Angle.Radian.Value<Double>, about point: Picture.Plane.Point<2>) -> Self {
        .rotation(angle.underlying, about: Vector([point[0], point[1]]))
    }
}

extension Picture.Transform {
    public init(
        placing anchor: Picture.Plane.Point<2> = Picture.Plane.Point<2>([0, 0]),
        at place: Picture.Plane.Point<2>,
        scale: Double = 1,
        facing: Double = 1,
        turn angle: Angle.Radian.Value<Double> = .zero
    ) {
        let (cosine, sine) = (scale * Double.cos(angle.underlying), scale * Double.sin(angle.underlying))
        let linear = Matrix<2, 2, Double>(rows: [[facing * cosine, -facing * sine], [sine, cosine]])
        let moved = linear.applied(to: Vector([anchor[0], anchor[1]]))
        self.init(linear: linear, translation: Vector([place[0] - moved[0], place[1] - moved[1]]))
    }
}
