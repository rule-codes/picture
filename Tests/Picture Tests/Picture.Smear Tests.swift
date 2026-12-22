import Picture
import Testing

extension `Picture Tests` {
    @Suite
    struct `A smear draws an image along the way it moved` {}
}

extension `Picture Tests`.`A smear draws an image along the way it moved` {
    typealias Tests = `Picture Tests`

    static let points: InlineArray<6, Vector<2, Double>> = [
        Vector([0, 0]), Vector([10, 0]), Vector([10, 10]), Vector([0, 10]), Vector([5, 5]), Vector([2, 7]),
    ]

    static func moved(_ by: Double) -> InlineArray<6, Vector<2, Double>> {
        InlineArray { index in Vector([points[index][0] + by, points[index][1]]) }
    }

    @Test
    func `It is the map back to where the points were, with a sample for each length they travelled`() {
        let smear = Picture.Smear(from: Self.points, to: Self.moved(9), length: 2, most: 20)
        let back = smear.transform.applied(to: Vector([14, 3]))
        #expect(Tests.close(back[0], 5, within: 1e-9) && Tests.close(back[1], 3, within: 1e-9))
        #expect(smear.samples == 5)
        #expect(Picture.Smear(from: Self.points, to: Self.moved(9), length: 2, most: 3).samples == 3)
        #expect(Picture.Smear(from: Self.points, to: Self.moved(9), length: 0, most: 20).samples == 1)
        #expect(Picture.Smear(from: Self.points, to: Self.points, length: 2, most: 20).samples == 1)
    }

    @Test
    func `Points on one spot say nothing of a move, so nothing is smeared`() {
        #expect(Picture.Smear(from: Self.points, to: InlineArray(repeating: Vector([1, 1])), length: 2, most: 20) == Picture.Smear())
    }

    @Test
    func `A still smear is the image in its box, and a moving one the mean of the image at its places`() throws {
        let image = Picture.Image([Tests.shape(4, .white)], in: .init(llx: 0, lly: 0, urx: 4, ury: 4), scale: 1)
        let box = Picture.Plane.Rectangle(llx: 0, lly: 0, urx: 4, ury: 4)
        let outline = [Tests.at(0, 0), Tests.at(4, 0), Tests.at(4, 4), Tests.at(0, 4)]
        let still = Picture.Smear()(image, in: box)
        #expect(still == [.fill(Picture.Plane.Path([try Picture.Plane.Polygon(vertices: outline)]), .image(image))])
        let smear = Picture.Smear(transform: .translation(Vector([-8, 0])), samples: 2)
        let mean = Picture.exposure(samples: 2) { fraction in
            var placed = image
            let by = -8 * (1 - fraction)
            placed.placement = Matrix<3, 3, Double>(Picture.Transform.translation(Vector([by, 0]))).multiplied(by: image.placement)
            guard let path = Picture.Plane.Path.polygon(vertices: outline.map { Tests.at($0[0] + by, $0[1]) }) else { return [] }
            return [.fill(path, .image(placed))]
        }
        #expect(smear(image, in: box) == mean)
        #expect(
            Picture.Smear(transform: .init(rows: [[.nan, 0, 0], [0, 1, 0]]), samples: 2)(image, in: box).elements.allSatisfy { element in
                if case .shape = element { false } else { true }
            }
        )
    }
}
