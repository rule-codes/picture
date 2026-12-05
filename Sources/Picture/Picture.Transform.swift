public import Angle
public import Matrix
import Numeric
import Vector

extension Picture.Transform {
    /// A move by `x` along a row and `y` from row to row.
    public static func translation(x: Double, y: Double) -> Self {
        .translation(Vector([x, y]))
    }

    /// A scale by a factor about a point, which stays where it is: `scale(_:about:)` of swift-matrix.
    public static func scale(_ factor: Double, about point: Picture.Plane.Point<2>) -> Self {
        .scale(factor, about: Vector([point[0], point[1]]))
    }

    /// A turn by an angle about a point, which stays where it is: `rotation(_:about:)` of swift-matrix. A
    /// positive angle turns x toward y, which on a screen, with y down, is clockwise.
    public static func rotation(_ angle: Angle.Radian.Value<Double>, about point: Picture.Plane.Point<2>) -> Self {
        .rotation(angle.underlying, about: Vector([point[0], point[1]]))
    }
}

extension Picture.Transform {
    /// The similarity that takes `anchor` to `place`, scaled by a factor and turned by an angle about it, and
    /// mirrored across the vertical through it for a `facing` of -1: a point p goes to
    /// place + F · scale · R(angle) · (p − anchor), F = diag(facing, 1), in this order: the anchor moved to the
    /// origin, scaled, turned (a positive angle turns x toward y, clockwise on a screen), mirrored, and moved to
    /// `place`. So the anchor lands on the place, lengths grow by the factor, and what faces the other way turns the
    /// other way too; a factor of 1, no angle and a facing of 1 is the translation by place − anchor. The anchor is
    /// the origin unless given.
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
