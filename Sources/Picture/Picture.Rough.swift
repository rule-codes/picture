public import Cardinal
import Noise
import Numeric
public import Threefry

extension Picture {
    /// Outlines roughened by seeded noise, as a hand draws them: the same seed gives the same outline.
    public enum Rough {}
}

extension Picture.Rough {
    /// `points` moved along their normals (`Polyline.normals(of:)`) by `amplitude` times swift-noise's three-octave
    /// wave at their length along the outline over `wave`. Two points or fewer are kept as they are.
    public static func wobbled(
        _ points: [Picture.Plane.Point<2>],
        amplitude: Double,
        wave: Double,
        seed: Threefry.Key
    ) -> [Picture.Plane.Point<2>] {
        guard points.count > 2 else { return points }
        let normals = Picture.Plane.Polyline.normals(of: points)
        let lengths = Picture.Plane.Polyline.lengths(of: points)
        var noise = Noise<1, Double>.Wave(Noise<1, Double>(seed: seed))
        return points.indices.map { index in
            let offset = normals[index].scaled(by: amplitude * noise.value(at: lengths[index] / wave))
            return Picture.Plane.Point<2>([points[index][0] + offset.x, points[index][1] + offset.y])
        }
    }

    /// `count` points around an ellipse of radii `rx` and `ry` about `center`, each radius scaled by 1 plus `rough`
    /// times swift-noise's three-octave wave at its place in the ring: a blot.
    public static func blob(
        center: Picture.Plane.Point<2>,
        rx: Double,
        ry: Double,
        rough: Double,
        seed: Threefry.Key,
        count: Cardinal = 14
    ) -> [Picture.Plane.Point<2>] {
        let total = Int(bitPattern: count)
        guard total > 0 else { return [] }
        var noise = Noise<1, Double>.Wave(Noise<1, Double>(seed: seed))
        return (0..<total).map { index in
            let angle = 2 * Double.pi * Double(index) / Double(total)
            let radius = 1 + rough * noise.value(at: Double(index) * 0.9)
            return Picture.Plane.Point<2>([center[0] + rx * radius * Double.cos(angle), center[1] + ry * radius * Double.sin(angle)])
        }
    }
}
