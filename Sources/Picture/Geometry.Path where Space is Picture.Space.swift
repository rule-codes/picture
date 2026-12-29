public import Geometry
public import Typesetting

extension Geometry.Path where Scalar == Double, Space == Picture.Space {
    public init(_ path: Typesetting.Plane.Path) {
        self = path.transformed(by: Picture.Transform(rows: [[1, 0, 0], [0, -1, 0]]), to: Picture.Space.self)
    }

    init(through corners: InlineArray<4, Picture.Plane.Point<2>>) {
        let sides: [Picture.Plane.Path.Segment] = [
            .line(.init(start: corners[0], end: corners[1])), .line(.init(start: corners[1], end: corners[2])), .line(.init(start: corners[2], end: corners[3])),
        ]
        self.init(subpaths: [.init(start: corners[0], segments: sides, isClosed: true)])
    }

    public static func circle(center: Picture.Plane.Point<2>, radius: Double) -> Self {
        do throws(Magnitude<Double>.Error) {
            return Self(try Picture.Plane.Circle(center: center, radius: radius))
        } catch {
            return Self(subpaths: [])
        }
    }
}
