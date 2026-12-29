import Numeric
import Picture
import Testing

extension `Picture Tests` {
    @Suite
    struct `A pose and a model move between two placements, and a scene is blurred by how its models moved` {}
}

extension `Picture Tests`.`A pose and a model move between two placements, and a scene is blurred by how its models moved` {
    typealias Tests = `Picture Tests`

    @Test
    func `A pose mixed toward another keeps both ends, goes straight and turns evenly`() throws {
        let start = Picture.Scene.Camera.Pose(at: Point([0, 1, 0]), yaw: Angle.Radian.Value(0.2))
        let end = Picture.Scene.Camera.Pose(at: Point([2, 1, -6]), yaw: Angle.Radian.Value(0.8))
        #expect(start.interpolated(to: end, at: 0) == start)
        #expect(start.interpolated(to: end, at: 1) == end)
        let quarter = start.interpolated(to: end, at: 0.25)
        let expected = Picture.Scene.Camera.Pose(at: Point([0.5, 1, -1.5]), yaw: Angle.Radian.Value(0.35))
        #expect((0..<9).allSatisfy { abs(quarter.rotation.rows[$0 / 3][$0 % 3] - expected.rotation.rows[$0 / 3][$0 % 3]) < 1e-12 })
        #expect((0..<3).allSatisfy { abs(quarter.place.coordinates.components[$0] - expected.place.coordinates.components[$0]) < 1e-12 })
        let lens = try Projection<Double>.perspective(fieldOfView: Angle.Radian.Value(0.9), aspect: 1, near: 0.5, far: 100, depth: .unit)
        let mixed = Picture.Scene.Camera(projection: lens, pose: start).interpolated(to: Picture.Scene.Camera(projection: lens, pose: end), at: 0.25)
        #expect((0..<16).allSatisfy { abs(mixed.view.rows[$0 / 4][$0 % 4] - quarter.view.rows[$0 / 4][$0 % 4]) < 1e-12 })
        let stretched = Picture.Scene.Camera.Pose(rotation: Matrix<3, 3, Double>(rows: [[2, 0, 0], [0, 1, 0], [0, 0, 1]]), place: Point([0, 0, 0]))
        let half = stretched.interpolated(to: Picture.Scene.Camera.Pose(at: Point([2, 0, 0])), at: 0.5)
        #expect(half.rotation[0, 0] == 1.5 && half.rotation[1, 1] == 1 && half.place[0] == 1)
    }

    @Test
    func `A similarity takes the anchor to the place, scaling lengths and turning angles`() {
        let anchor = Tests.at(3, -2)
        let place = Tests.at(10, 20)
        let transform = Picture.Transform(placing: anchor, at: place, scale: 2.5, turn: Angle.Radian.Value(0.7))
        let moved = transform.applied(to: Vector([anchor[0], anchor[1]]))
        #expect(Tests.close(Tests.at(moved[0], moved[1]), place, within: 1e-12))
        let other = transform.applied(to: Vector([anchor[0] + 1, anchor[1]]))
        #expect(Tests.close(Tests.at(other[0] - moved[0], other[1] - moved[1]), Tests.at(2.5 * Double.cos(0.7), 2.5 * Double.sin(0.7)), within: 1e-12))
        #expect(Picture.Transform(placing: anchor, at: place) == .translation(x: 7, y: 22))
    }

    @Test
    func `A placing that faces the other way mirrors across the place, and turns the other way`() {
        let place = Tests.at(10, 20)
        let facing = Picture.Transform(at: place, scale: 2, facing: -1, turn: Angle.Radian.Value(Double.pi / 2))
        let moved = facing.applied(to: Vector([3, 0]))
        #expect(Tests.close(Tests.at(moved[0], moved[1]), Tests.at(10, 26), within: 1e-12))
        let level = Picture.Transform(at: place, scale: 2, facing: -1).applied(to: Vector([3, 1]))
        #expect(Tests.close(Tests.at(level[0], level[1]), Tests.at(4, 22), within: 1e-12))
    }

    static func scene(_ transform: Matrix<4, 4, Double>) throws -> Picture.Scene {
        let vertices: [Point::Point<3, Double>] = [Point([-2, -1, 0]), Point([3, 1, 0]), Point([1, 2, 0]), Point([-1, -2, 0])]
        let mesh = try Mesh(vertices: vertices, faces: [])
        let camera = try `Picture Tests`.`A camera sees a point at a place with its distance, through haze, and mixes toward another`.camera(at: Point([0, 0, 0]))
        return Picture.Scene(
            camera: camera,
            viewport: `Picture Tests`.`A camera sees a point at a place with its distance, through haze, and mixes toward another`.viewport,
            models: [.init(mesh, transform: transform, material: .flat(.init(red: 1, green: 1, blue: 1)))]
        )
    }

    @Test
    func `A scene's exposure since an earlier placement of a model blurs along the model's way`() throws {
        let now = try Self.scene(.translation(Vector([0, 0, -10])))
        let then = try Self.scene(.translation(Vector([0, 0, -12])))
        for exposure: Picture.Exposure in [.samples(4), .bands(2)] {
            #expect(now.exposure(since: now, exposure) == Picture([.scene(now)]))
            #expect(now.exposure(since: then, shutter: 0, exposure) == Picture([.scene(now)]))
        }
        let samples = now.exposure(since: then, .samples(4))
        let start = try #require(Matrix<4, 4, Double>.Rigid(then.models[0].transform, within: 1e-6))
        let end = try #require(Matrix<4, 4, Double>.Rigid(now.models[0].transform, within: 1e-6))
        let expected = Picture.exposure(samples: 4) { fraction in
            var scene = now
            scene.models[0].transform = start.interpolated(to: end, at: fraction).matrix
            return [.scene(scene)]
        }
        #expect(samples == expected)
        let zoom = try #require(now.smear(since: then))
        for vertex in now.models[0].mesh.vertices {
            let seen = try #require(now.position(of: vertex, in: now.models[0])).point
            let was = try #require(then.position(of: vertex, in: then.models[0])).point
            #expect(Tests.close(zoom.source(of: seen, at: 1), was, within: 1e-6))
        }
        #expect(now.smear(since: now) == nil)
    }
}

extension `Picture Tests` {
    @Suite
    struct `A scene moves where no turn joins its placements, and where no model is seen` {}
}

extension `Picture Tests`.`A scene moves where no turn joins its placements, and where no model is seen` {
    typealias Tests = `Picture Tests`

    static func scene(_ transform: Matrix<4, 4, Double>) throws -> Picture.Scene {
        var scene = try `Picture Tests`.`A scene places points of a model in the picture`.flat()
        let mesh = try Mesh(vertices: [Point::Point<3, Double>([0, 0, 0]), Point([1, 0, 0]), Point([0, 1, 0])], faces: [])
        scene.models = [.init(mesh, transform: transform, material: .flat(.white)), .init(.empty, material: .flat(.white))]
        return scene
    }

    @Test
    func `Placements that scale are mixed entry by entry`() throws {
        let then = Matrix<4, 4, Double>(rows: [[1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, -5], [0, 0, 0, 1]])
        let now = Matrix<4, 4, Double>(rows: [[3, 0, 0, 4], [0, 1, 0, 0], [0, 0, 1, -5], [0, 0, 0, 1]])
        let middle = Matrix<4, 4, Double>(rows: [[2, 0, 0, 2], [0, 1, 0, 0], [0, 0, 1, -5], [0, 0, 0, 1]])
        #expect(try Self.scene(now).exposure(since: try Self.scene(then), .samples(1)) == Picture.exposure(samples: 1) { _ in [.scene(try Self.scene(middle))] })
    }

    @Test
    func `Models behind the camera or without points are one band`() throws {
        let behind = try Self.scene(.translation(Vector([0, 0, 5])))
        let before = try Self.scene(.translation(Vector([1, 0, 5])))
        let picture = behind.exposure(since: before, .bands(3))
        #expect(picture.elements.count == 1)
    }

    static func scene(at distances: [Double]) throws -> Picture.Scene {
        var scene = try Self.scene(.identity)
        let mesh = scene.models[0].mesh
        scene.models = distances.map {
            .init(mesh, transform: .init(rows: [[1, 0, 0, -1.0 / 3], [0, 1, 0, -1.0 / 3], [0, 0, 1, -$0], [0, 0, 0, 1]]), material: .flat(.white))
        }
        return scene
    }

    @Test
    func `As many bands as can be asked for are no more than the scene has models`() throws {
        let now = try Self.scene(at: [2, 4, 8])
        let picture = now.exposure(since: try Self.scene(at: [3, 5, 9]), .bands(Cardinal(UInt(Int.max))))
        #expect(picture.elements.count == 3)
    }

    @Test
    func `A model too near to have a share of the depth goes with the nearest`() throws {
        let now = try Self.scene(at: [0x1p-1030, 1, 10])
        let picture = now.exposure(since: try Self.scene(at: [0x1p-1030, 2, 11]), .bands(2))
        #expect(picture.elements.count == 2)
    }

    @Test
    func `A path that starts before the camera and ends behind it has no projection`() throws {
        let scene = try `Picture Tests`.`A scene places points of a model in the picture`.deep()
        let turned = Matrix<4, 4, Double>(rows: [[0, 0, 1, 0], [0, 1, 0, 0], [1, 0, 0, -3], [0, 0, 0, 1]])
        for (reach, seen) in [(2.0, true), (4, false)] {
            let path = try #require(Picture.Plane.Path.polygon(vertices: [Tests.at(0, 0), Tests.at(1, 1), Tests.at(reach, 0)]))
            #expect((try scene.projected(path, in: turned, tolerance: 0.01) != nil) == seen)
        }
    }

    @Test
    func `A smear leaves out the points behind the camera, and a model without an earlier place moved only with the camera`() throws {
        let deep = try `Picture Tests`.`A scene places points of a model in the picture`.deep()
        func scene(_ points: [Point::Point<3, Double>], at x: Double) throws -> Picture.Scene {
            var scene = deep
            scene.models = [.init(try Mesh(vertices: points, faces: []), transform: .translation(Vector([x, 0, 0])), material: .flat(.white))]
            return scene
        }
        let ahead: [Point::Point<3, Double>] = [Point([0, 0, -4]), Point([1, 0, -4]), Point([0, 1, -4])]
        let smear = try #require(try scene(ahead, at: 0.5).smear(since: scene(ahead, at: 0)))
        #expect(try scene(ahead + [Point([0, 0, 4])], at: 0.5).smear(since: scene(ahead + [Point([0, 0, 4])], at: 0)) == smear)
        #expect(try scene(ahead, at: 0.5).smear(since: deep) == nil)
    }

    @Test
    func `Models at one distance are one band`() throws {
        let picture = try Self.scene(at: [4, 4, 4]).exposure(since: try Self.scene(at: [5, 5, 5]), .bands(3))
        #expect(picture.elements.count == 1)
    }

    @Test
    func `A model behind the camera has a band of its own beside models at one distance`() throws {
        let picture = try Self.scene(at: [4, 4, -4]).exposure(since: try Self.scene(at: [5, 5, -5]), .bands(3))
        #expect(picture.elements.count == 2)
    }

    @Test
    func `A band draws its own models where they were, and smears them to where they are`() throws {
        let deep = try `Picture Tests`.`A scene places points of a model in the picture`.deep()
        func scene(at distances: [Double]) throws -> Picture.Scene {
            var scene = deep
            scene.models = try Self.scene(at: distances).models
            return scene
        }
        let (now, then) = (try scene(at: [2, 8]), try scene(at: [3, 9]))
        let bands = [1, 0].map { index in
            var (after, before) = (now, then)
            after.models = [now.models[index]]
            before.models = [then.models[index]]
            return (after, before)
        }
        let expected = try bands.map { after, before in
            Picture.Element.layer(Picture.Layer([.scene(before)], effects: [.zoom(try #require(after.smear(since: before)))]))
        }
        #expect(now.exposure(since: then, .bands(2)) == Picture(expected))
    }

    @Test
    func `A model that the earlier scene did not have stays where it is`() throws {
        let now = try Self.scene(at: [2, 4])
        let picture = now.exposure(since: try Self.scene(at: [3]), .samples(1))
        guard case .scene(let scene) = try #require(picture.elements.first) else { throw Missing() }
        #expect(scene.models[0] != now.models[0])
        #expect(scene.models[1] == now.models[1])
    }

    struct Missing: Swift.Error {}

    @Test
    func `A move that no sample or band shows is the scene itself`() throws {
        let now = try Self.scene(at: [2, 4])
        let then = try Self.scene(at: [3, 6])
        #expect(now.exposure(since: then, .samples(0)) == [.scene(now)])
        #expect(now.exposure(since: then, .bands(0)) == [.scene(now)])
        #expect(now.exposure(since: then, shutter: 1e-20, .samples(3)) == [.scene(now)])
    }

    @Test
    func `Two points are enough to say how a scene moved, if they moved by a millionth`() throws {
        let lens = try Projection<Double>(.orthographic, left: -4, right: 4, bottom: -4, top: 4, near: 1, far: 9, depth: .unit)
        func scene(_ points: Int, at x: Double) throws -> Picture.Scene {
            let mesh = try Mesh<Point::Point<3, Double>>(vertices: [Point([0, 0, -2]), Point([2, 0, -2])].prefix(points).map { $0 }, faces: [])
            let moved = Matrix<4, 4, Double>.translation(Vector([x, 0, 0]))
            return Picture.Scene(
                camera: .init(projection: lens),
                viewport: .init(llx: 0, lly: 0, urx: 8, ury: 8),
                models: [.init(mesh, transform: moved, material: .flat(.white))]
            )
        }
        #expect(try scene(2, at: 1).smear(since: scene(2, at: 0)) != nil)
        #expect(try scene(1, at: 1).smear(since: scene(1, at: 0)) == nil)
        #expect(try scene(2, at: 0x1p-20).smear(since: scene(2, at: 0)) != nil)
        #expect(try scene(2, at: 0x1p-21).smear(since: scene(2, at: 0)) == nil)
    }

    @Test
    func `Points at one place on the screen move without a change of size`() throws {
        let lens = try Projection<Double>(.orthographic, left: -4, right: 4, bottom: -4, top: 4, near: 1, far: 9, depth: .unit)
        func scene(at x: Double) throws -> Picture.Scene {
            let mesh = try Mesh<Point::Point<3, Double>>(vertices: [Point([0, 0, -2]), Point([0, 0, -3])], faces: [])
            return Picture.Scene(
                camera: .init(projection: lens),
                viewport: .init(llx: 0, lly: 0, urx: 8, ury: 8),
                models: [.init(mesh, transform: .translation(Vector([x, 0, 0])), material: .flat(.white))]
            )
        }
        let (after, before) = (try scene(at: 1), try scene(at: 0))
        let now = try #require(after.position(of: Point([0, 0, -2]), in: after.models[0])?.point)
        let then = try #require(before.position(of: Point([0, 0, -2]), in: before.models[0])?.point)
        let zoom = try #require(after.smear(since: before))
        #expect(zoom.amount == 1e-6)
        #expect(abs(now[0] + (zoom.center[0] - now[0]) * zoom.amount - then[0]) < 1e-9)
        #expect(abs(now[1] + (zoom.center[1] - now[1]) * zoom.amount - then[1]) < 1e-9)
    }
}
