public import Point
public import Projection

extension Picture.Scene {
    public struct Position: Sendable, Hashable {
        public var point: Picture.Plane.Point<2>
        public var depth: Double

        public init(point: Picture.Plane.Point<2>, depth: Double) {
            self.point = point
            self.depth = depth
        }
    }
}

extension Picture.Scene.Position {
    @inlinable
    public init(_ normalized: Point::Point<3, Double>, in viewport: Picture.Plane.Rectangle) {
        guard let viewport = Picture.Scene.viewport(of: viewport) else {
            self.init(point: Picture.Plane.Point<2>([viewport.llx.underlying, viewport.lly.underlying]), depth: normalized[2])
            return
        }
        let point = viewport.point(Point::Point<2, Double>(x: normalized[0], y: normalized[1]))
        self.init(point: Picture.Plane.Point<2>([point.x, point.y]), depth: normalized[2])
    }
}

extension Picture.Scene {
    @usableFromInline
    package static func viewport(of rectangle: Picture.Plane.Rectangle) -> Projection<Double>.Viewport? {
        let (x, y) = (rectangle.llx.underlying, rectangle.lly.underlying)
        do throws(Projection<Double>.Error) {
            return try Projection<Double>.Viewport(
                x: x,
                y: y,
                width: rectangle.urx.underlying - x,
                height: rectangle.ury.underlying - y,
                direction: .downward
            )
        } catch {
            return nil
        }
    }
}
