public import Cardinal
public import Geometry
import Numeric

extension Geometry<Double, Picture.Space>.Ellipse {
    public static func points(
        center: Picture.Plane.Point<2>,
        rx: Double,
        ry: Double,
        count: Cardinal = 10,
        turn: Double = 0
    ) -> [Picture.Plane.Point<2>] {
        let total = Int(bitPattern: count)
        guard total > 0 else { return [] }
        return (0..<total).map { index in
            let angle = turn + 2 * Double.pi * Double(index) / Double(total)
            return Picture.Plane.Point<2>([
                center[0] + rx * Double.cos(angle),
                center[1] + ry * Double.sin(angle),
            ])
        }
    }
}
