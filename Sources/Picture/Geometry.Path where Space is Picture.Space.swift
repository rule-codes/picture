public import Geometry
public import Typesetting

extension Geometry.Path where Scalar == Double, Space == Picture.Space {
    public init(_ path: Typesetting.Plane.Path) {
        self = path.transformed(by: Picture.Transform(rows: [[1, 0, 0], [0, -1, 0]]), to: Picture.Space.self)
    }

    public static func circle(center: Picture.Plane.Point<2>, radius: Double) -> Self {
        do throws(Magnitude<Double>.Error) {
            return Self(try Picture.Plane.Circle(center: center, radius: radius))
        } catch {
            return Self(subpaths: [])
        }
    }
}
