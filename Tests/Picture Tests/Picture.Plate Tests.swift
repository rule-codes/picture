import Picture
import Testing

extension `Picture Tests` {
    @Suite
    struct `A plate is a surface inside corners, with a coat and an edge` {}
}

extension `Picture Tests`.`A plate is a surface inside corners, with a coat and an edge` {
    static let glass = Picture.Glass(.body(.init(index: 1.5)), tint: Picture.Color(gray: 1, alpha: 0.1), frost: 4)

    @Test
    func `Corners give a rectangle's region and outline: circular, continuous and a capsule`() {
        let frame = Picture.Plane.Rectangle(llx: 0, lly: 0, urx: 200, ury: 60)
        #expect(Picture.Corners.circular(12).region(frame) == .rectangle(frame, radius: 12))
        #expect(Picture.Corners.capsule.region(frame) == .capsule(frame))
        #expect(Picture.Corners.continuous(20, exponent: 5).region(frame) == .superellipse(.init(frame, radius: 20, exponent: 5)))
        #expect(Picture.Corners.circular(12).path(frame) == Picture.Plane.Path(frame, radius: 12))
        #expect(Picture.Corners.capsule.path(frame) == Picture.Plane.Path(frame, radius: 30))
    }

    @Test
    func `A continuous corner's outline has every vertex on the region's boundary`() {
        let frame = Picture.Plane.Rectangle(llx: 0, lly: 0, urx: 200, ury: 60)
        let corners = Picture.Corners.continuous(20, exponent: 5)
        let region = corners.region(frame)
        for segment in corners.path(frame).subpaths[0].segments {
            guard let start = segment.start else { continue }
            #expect(Swift.abs(region.distance(to: start)) < 1e-9)
        }
    }

    @Test
    func `A surface is a fill of the outline, or a pane over the region: frosted is a glass without a body`() {
        let frame = Picture.Plane.Rectangle(llx: 0, lly: 0, urx: 200, ury: 60)
        let corners = Picture.Corners.continuous(20, exponent: 5)
        #expect(Picture.Surface.fill(.white).elements(frame, corners: corners) == [.fill(corners.path(frame), .solid(.white))])
        #expect(Picture.Surface.fill(.clear).elements(frame, corners: corners).isEmpty)
        let coat = Picture.Color(gray: 0, alpha: 0.3)
        #expect(
            Picture.Surface.frosted(deviation: 8, coat: coat).elements(frame, corners: corners)
                == [.pane(Picture.Glass.Pane(corners.region(frame), glass: Picture.Glass(tint: coat, frost: 8), thickness: 0, boundary: 0))]
        )
        #expect(
            Picture.Surface.glass(Self.glass, thickness: 12, boundary: 14, distance: 10).elements(frame, corners: corners)
                == [.pane(Picture.Glass.Pane(corners.region(frame), glass: Self.glass, thickness: 12, boundary: 14, distance: 10))]
        )
    }

    @Test
    func `A plate is its surface, then one shape of its outline filled with its coat from top to foot and stroked with its edge`() {
        let frame = Picture.Plane.Rectangle(llx: 10, lly: 20, urx: 210, ury: 80)
        let corners = Picture.Corners.continuous(20, exponent: 5)
        let surface = Picture.Surface.frosted(deviation: 8, coat: .clear)
        #expect(Picture.Plate(surface: surface, corners: corners).elements(frame) == surface.elements(frame, corners: corners))
        let coat = Picture.Gradient([.init(offset: 0, color: .white), .init(offset: 1, color: .black)])
        let plate = Picture.Plate(surface: surface, corners: corners, edge: .init(color: .white, pen: 2), coat: coat)
        let shape = Picture.Shape(
            corners.path(frame),
            fill: .init(.linear(.init(from: Picture.Plane.Point<2>([0, 20]), to: Picture.Plane.Point<2>([0, 80]), coat))),
            stroke: .init(.solid(.white), pen: .init(width: 2, join: .round, cap: .round))
        )
        #expect(plate.elements(frame) == surface.elements(frame, corners: corners) + [.shape(shape)])
        #expect(plate.elements(frame, outline: corners.path(frame)) == plate.elements(frame))
        let edged = Picture.Plate(surface: .fill(.clear), corners: corners, edge: .init(color: .white, pen: 2))
        #expect(edged.elements(frame) == [.stroke(corners.path(frame), .solid(.white), width: 2, join: .round, cap: .round)])
    }

    @Test
    func `A plate with only a coat or only an edge draws that, and with neither its surface alone`() {
        let frame = Picture.Plane.Rectangle(llx: 10, lly: 20, urx: 210, ury: 80)
        let outline = Picture.Plane.Path(frame)
        let coat = Picture.Gradient([.init(offset: 0, color: .white), .init(offset: 1, color: .black)])
        let bare = Picture.Plate(surface: .fill(.white), corners: .circular(4))
        let surface = Picture.Surface.fill(.white).elements(frame, corners: .circular(4))
        #expect(bare.elements(frame, outline: outline) == surface)
        for plate in [Picture.Plate(surface: .fill(.white), corners: .circular(4), coat: coat), .init(surface: .fill(.white), corners: .circular(4), edge: .init(color: .black, pen: 1))] {
            for elements in [plate.elements(frame), plate.elements(frame, outline: outline)] {
                #expect(elements.count == surface.count + 1)
                guard case .shape(let shape) = elements.last else { continue }
                #expect((shape.fill != nil) == (plate.coat != nil) && (shape.stroke != nil) == (plate.edge != nil))
            }
        }
    }
}
