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

extension `Picture Tests`.`Rough outlines and reveals are the same for the same seed` {
    @Test
    func `A wobbled line keeps its count of points, each moved across the line by no more than twice the amplitude`() {
        let line = (0..<20).map { Picture.Plane.Point<2>([Double($0) * 3, 7]) }
        let wobbled = Picture.Rough.wobbled(line, amplitude: 2, wave: 5, seed: .init(seed: 3))
        #expect(wobbled.count == line.count && wobbled != line)
        for (moved, still) in zip(wobbled, line) {
            #expect(abs(moved[0] - still[0]) < 1e-9 && abs(moved[1] - still[1]) <= 4)
        }
        #expect(wobbled == Picture.Rough.wobbled(line, amplitude: 2, wave: 5, seed: .init(seed: 3)))
        #expect(Picture.Rough.wobbled(Array(line.prefix(2)), amplitude: 2, wave: 5, seed: .init(seed: 3)) == Array(line.prefix(2)))
    }

    @Test
    func `An ellipse's points lie on it, evenly turned`() {
        let points = Picture.Plane.Ellipse.points(center: .init([5, 1]), rx: 4, ry: 2, count: 4)
        #expect(points.count == 4)
        #expect(points.allSatisfy { abs((($0[0] - 5) / 4) * (($0[0] - 5) / 4) + (($0[1] - 1) / 2) * (($0[1] - 1) / 2) - 1) < 1e-9 })
        #expect(points[0] == Picture.Plane.Point<2>([9, 1]))
        #expect(Picture.Plane.Ellipse.points(center: .init([5, 1]), rx: 4, ry: 2, count: 0).isEmpty)
    }

    @Test
    func `A blob without points is empty`() {
        #expect(Picture.Rough.blob(center: .init([1, 1]), rx: 4, ry: 2, rough: 0.1, seed: .init(seed: 3), count: 0).isEmpty)
    }
}
