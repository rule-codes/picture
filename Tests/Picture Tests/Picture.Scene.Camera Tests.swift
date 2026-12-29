import Numeric
import Picture
import Testing

extension `Picture Tests`.`A scene places points of a model in the picture` {
    @Test
    func `A lens is the perspective projection of the same arguments`() throws {
        let field = Angle.Radian.Value(0.6)
        let camera = try Picture.Scene.Camera(fieldOfView: field, aspect: 16 / 9, near: 1, far: 60, depth: .unit)
        let projection = try Projection<Double>.perspective(fieldOfView: field, aspect: 16 / 9, near: 1, far: 60, depth: .unit)
        #expect(camera == Picture.Scene.Camera(projection: projection))
        #expect(throws: Projection<Double>.Error.self) {
            try Picture.Scene.Camera(fieldOfView: field, aspect: 1, near: -1, far: 60, depth: .unit)
        }
    }

    @Test
    func `An eye at a place, turned by three angles, sees what lies along its line of sight ahead`() throws {
        let projection = try Projection<Double>(.perspective, left: -1, right: 1, bottom: -1, top: 1, near: 1, far: 100, depth: .unit)
        let still = Picture.Scene.Camera(projection: projection, at: Point([0, 0, 0]))
        #expect(still.view == .identity)
        let placed = Picture.Scene.Camera(projection: projection, at: Point([1, 2, 3]))
        #expect(placed.view == .translation(Vector([-1, -2, -3])))
        let quarter = Angle.Radian.Value(Double.pi / 2)
        func ahead(_ camera: Picture.Scene.Camera, _ point: Point::Point<3, Double>) -> Vector<4, Double> {
            camera.view.applied(to: Vector([point[0], point[1], point[2], 1]))
        }
        let left = Picture.Scene.Camera(projection: projection, at: Point([1, 2, 3]), yaw: quarter)
        let seen = ahead(left, Point([-4, 2, 3]))
        #expect(abs(seen[0]) < 1e-12 && abs(seen[1]) < 1e-12 && abs(seen[2] + 5) < 1e-12)
        let up = Picture.Scene.Camera(projection: projection, at: Point([0, 0, 0]), pitch: quarter)
        let above = ahead(up, Point([0, 7, 0]))
        #expect(abs(above[0]) < 1e-12 && abs(above[1]) < 1e-12 && abs(above[2] + 7) < 1e-12)
        let banked = Picture.Scene.Camera(projection: projection, at: Point([0, 0, 0]), roll: quarter)
        let right = ahead(banked, Point([1, 0, -5]))
        #expect(abs(right[0]) < 1e-12 && abs(right[1] + 1) < 1e-12 && right[2] == -5)
    }

    @Test
    func `A camera at a distance with a field of view stands on +z and fills the field at that distance`() throws {
        let viewport = Picture.Plane.Rectangle(llx: 0, lly: 0, urx: 1600, ury: 900)
        let field = Angle.Radian.Value(0.6)
        let camera = try Picture.Scene.Camera(distance: 10, fieldOfView: field, viewport: viewport, near: 0.05, far: 100, depth: .unit)
        let lens = try Picture.Scene.Camera(fieldOfView: field, aspect: 1600.0 / 900, near: 0.05, far: 100, depth: .unit)
        #expect(camera == Picture.Scene.Camera(projection: lens.projection, view: .translation(Vector([0, 0, -10]))))
        let middle = try #require(camera.place(of: Point([0, 0, 0]), viewport: viewport))
        #expect(abs(middle[0] - 800) < 1e-9 && abs(middle[1] - 450) < 1e-9)
        let edge = try #require(camera.place(of: Point([0, 10 * Double.tan(0.3), 0]), viewport: viewport))
        #expect(abs(edge[0] - 800) < 1e-9 && abs(edge[1] - 0) < 1e-9)
        #expect(throws: Projection<Double>.Error.self) {
            try Picture.Scene.Camera(distance: 10, fieldOfView: field, viewport: viewport, near: -1, far: 100, depth: .unit)
        }
        #expect(throws: Projection<Double>.Error.self) {
            try Picture.Scene.Camera(distance: 10, fieldOfView: field, viewport: .init(llx: 0, lly: 0, urx: 1600, ury: 0), near: 0.05, far: 100, depth: .unit)
        }
    }

    @Test
    func `A place is where the camera shows a point ahead of it, beyond a nearest distance`() throws {
        let viewport = Picture.Plane.Rectangle(llx: 0, lly: 0, urx: 1600, ury: 900)
        let camera = try Picture.Scene.Camera(distance: 10, fieldOfView: Angle.Radian.Value(0.6), viewport: viewport, near: 0.05, far: 100, depth: .unit)
        for point: Point::Point<3, Double> in [Point([0, 0, 0]), Point([2, -1, 3]), Point([-4, 3, -20])] {
            #expect(camera.place(of: point, viewport: viewport) == camera.sight(of: point, viewport: viewport)?.position.point)
        }
        let close = Point::Point<3, Double>([0, 0, 9.9])
        #expect(camera.place(of: close, viewport: viewport) != nil)
        #expect(camera.place(of: close, viewport: viewport, beyond: 0.3) == nil)
        #expect(camera.place(of: Point([0, 0, 9.98]), viewport: viewport) == nil)
        #expect(camera.place(of: Point([0, 0, 10]), viewport: viewport) == nil)
        #expect(camera.place(of: Point([0, 0, 20]), viewport: viewport) == nil)
        let moved = Matrix<4, 4, Double>.translation(Vector([0, 0, 9.9]))
        #expect(camera.place(of: Point([0, 0, 0]), in: moved, viewport: viewport, beyond: 0.3) == nil)
    }

    @Test
    func `A focus blurs a point by the circle of confusion, nothing at its distance and nothing without one`() throws {
        let focus = Picture.Scene.Camera.Focus(distance: 10, aperture: 8)
        #expect(focus.blur(at: 10) == 0)
        #expect(focus.blur(at: 20) == 4)
        #expect(focus.blur(at: 5) == 8)
        #expect(focus.blur(at: -1) == 0)
        let viewport = Picture.Plane.Rectangle(llx: 0, lly: 0, urx: 1600, ury: 900)
        let camera = try Picture.Scene.Camera(distance: 10, fieldOfView: Angle.Radian.Value(0.6), viewport: viewport, near: 0.05, far: 100, depth: .unit)
        let point = Point::Point<3, Double>([1, 0.5, -10])
        let sharp = try #require(camera.sight(of: point, viewport: viewport))
        let blurred = try #require(camera.sight(of: point, viewport: viewport, focus: focus))
        #expect(sharp.blur == 0)
        #expect(blurred.blur == focus.blur(at: blurred.distance))
        #expect(blurred.blur > 0)
        #expect(blurred.position == sharp.position && blurred.distance == sharp.distance)
    }

    @Test
    func `A viewport without a height places nothing, and a place at no finite distance is none`() throws {
        let flat = Picture.Plane.Rectangle(llx: 3, lly: 4, urx: 9, ury: 4)
        let viewport = Picture.Plane.Rectangle(llx: 0, lly: 0, urx: 200, ury: 100)
        let camera = try Picture.Scene.Camera(fieldOfView: Angle.Radian.Value(1), aspect: 2, near: 1, far: 2, depth: .unit)
        #expect(camera.radius(of: 1, at: Point([0, 0, -2]), viewport: flat) == nil)
        #expect(camera.point(under: `Picture Tests`.at(1, 1), distance: 2, viewport: flat) == nil)
        #expect(Picture.Scene.Position(Point([0.5, 0.5, 0.25]), in: flat) == Picture.Scene.Position(point: `Picture Tests`.at(3, 4), depth: 0.25))
        #expect(camera.point(under: `Picture Tests`.at(1, 1), distance: .infinity, viewport: viewport) == nil)
        #expect(camera.distance(at: 2) == nil)
        let ahead = Point::Point<3, Double>([0, 0, -1.5])
        #expect(camera.place(of: ahead, viewport: viewport, beyond: 1.5) == nil)
        #expect(camera.place(of: ahead, viewport: viewport, beyond: 1.4375) != nil)
        #expect(abs(try #require(camera.distance(at: 1)) - 2) < 1e-12)
    }
}
