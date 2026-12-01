import Picture
import Testing

extension `Picture Tests` {
    @Suite
    struct `Rough outlines and reveals are the same for the same seed` {}
}

extension `Picture Tests`.`Rough outlines and reveals are the same for the same seed` {
    @Test
    func `A blob has its count of points, near its radii, the same for the same seed`() {
        let centre = Picture.Plane.Point<2>([100, 50])
        let blob = Picture.Rough.blob(center: centre, rx: 40, ry: 20, rough: 0.1, seed: .init(seed: 3))
        #expect(blob.count == 14)
        #expect(blob == Picture.Rough.blob(center: centre, rx: 40, ry: 20, rough: 0.1, seed: .init(seed: 3)))
        #expect(blob.allSatisfy { point in abs(point[0] - 100) <= 40 * 1.3 && abs(point[1] - 50) <= 20 * 1.3 })
    }

    @Test
    func `A reveal's edge lies around its seed at its size, and a seed of no size reveals nothing`() {
        let seed = Picture.Reveal.Seed(Picture.Plane.Point<2>([0, 0]), rx: 10, ry: 10, size: 1)
        let reveal = Picture.Reveal([seed, .init(Picture.Plane.Point<2>([50, 0]), rx: 10, ry: 10, size: 0)], key: .init(seed: 5), time: 2)
        let edge = reveal.outline(0)
        #expect(edge.count == 96)
        #expect(edge.allSatisfy { point in (point[0] * point[0] + point[1] * point[1]).squareRoot() < 10 * 2 })
        #expect(reveal.outline(1).allSatisfy { $0 == Picture.Plane.Point<2>([50, 0]) })
    }
}
