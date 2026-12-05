public import Cardinal
public import Geometry
import Numeric

extension Geometry.Ellipse where Scalar == Double, Space == Picture.Space {
    /// `count` points around the ellipse of radii `rx` along x and `ry` along y about `center`, evenly spaced in its
    /// parameter from `turn` radians on: the point at parameter t is center + (rx cos t, ry sin t). At no turn they
    /// are the ellipse's `vertices(count:)`.
    public static func points(
        center: Picture.Plane.Point<2>,
        rx: Double,
        ry: Double,
        count: Cardinal = 10,
        turn: Double = 0
    ) -> [Picture.Plane.Point<2>] {
        let total = Int(bitPattern: count)
        guard total > 0 else { return [] }
        if turn == 0 {
            return Self(center: center, semiaxes: .init(major: .quantized(rx), minor: .quantized(ry))).vertices(count: count)
        }
        return (0..<total).map { index in
            let angle = turn + 2 * Double.pi * Double(index) / Double(total)
            return Picture.Plane.Point<2>([
                center[0] + rx * Double.cos(angle),
                center[1] + ry * Double.sin(angle),
            ])
        }
    }
}
