public import Geometry
public import Matrix
public import Point
internal import Product_Macro
import Standard_Library_Extensions

extension Picture {
    @Memberwise
    public struct Scene: Sendable, Hashable {
        public var camera: Camera
        public var viewport: Picture.Plane.Rectangle
        public var models: [Model]
        public var haze: Haze?

        public var shadows: [Picture.Glass.Shadow] = []
    }
}

extension Picture.Scene {
    public func position(of point: Point::Point<3, Double>, in model: Model) -> Position? {
        position(of: point, through: camera.map(of: model.transform))
    }

    @inlinable
    public func position(of point: Point::Point<3, Double>, through map: Matrix<4, 4, Double>) -> Position? {
        guard let normalized = Camera.normalized(point, through: map) else { return nil }
        return Position(normalized, in: viewport)
    }

    public func point(under point: Picture.Plane.Point<2>, distance: Double) -> Point::Point<3, Double>? {
        camera.point(under: point, distance: distance, viewport: viewport)
    }

    public func placement(at point: Picture.Plane.Point<2>, distance: Double) -> Matrix<4, 4, Double>? {
        camera.placement(at: point, distance: distance, viewport: viewport)
    }

    public func sight(of point: Point::Point<3, Double>, in model: Model) -> Camera.Sight? {
        camera.sight(of: point, in: model.transform, viewport: viewport)
    }
}

extension Picture.Scene {
    public func projected(
        _ path: Picture.Plane.Path,
        in model: Matrix<4, 4, Double>,
        tolerance: Picture.Plane.Length
    ) throws(Picture.Plane.Path.Error) -> Picture.Plane.Path? {
        let map = camera.map(of: model)
        let flat = try path.flattened(tolerance: tolerance)
        var subpaths: [Picture.Plane.Path.Subpath] = []
        func place(_ vertex: Picture.Plane.Point<2>) -> Picture.Plane.Point<2>? {
            position(of: Point::Point<3, Double>([vertex[0], vertex[1], 0]), through: map)?.point
        }
        for subpath in flat.subpaths {
            guard let start = place(subpath.start) else { return nil }
            var last = start
            var lines: [Picture.Plane.Path.Segment] = []
            lines.reserveCapacity(subpath.segments.count)
            for segment in subpath.segments {
                guard let end = segment.end.flatMap(place) else { return nil }
                lines.append(.line(.init(start: last, end: end)))
                last = end
            }
            subpaths.append(Picture.Plane.Path.Subpath(start: start, segments: lines, isClosed: subpath.isClosed))
        }
        return Picture.Plane.Path(subpaths: subpaths)
    }
}

extension Picture.Scene {
    public func exposure(since earlier: Picture.Scene, shutter: Double = 1, _ exposure: Picture.Exposure) -> Picture {
        guard shutter > 0 else { return [.scene(self)] }
        let opened = interpolated(since: earlier, at: 1 - shutter)
        guard opened != self else { return [.scene(self)] }
        switch exposure {
        case .samples(let samples):
            guard samples > .zero else { return [.scene(self)] }
            return Picture.exposure(samples: samples) { fraction in
                [.scene(interpolated(since: opened, at: fraction))]
            }

        case .bands(let bands):
            guard bands > .zero else { return [.scene(self)] }
            var members: [Int: (now: [Model], then: [Model])] = [:]
            for ((now, then), place) in zip(zip(models, opened.models), places(among: Int(clamping: bands))) {
                members[place, default: ([], [])].now.append(now)
                members[place, default: ([], [])].then.append(then)
            }
            return Picture(
                members.sorted { $0.key < $1.key }.map { _, members in
                    var band = self
                    band.models = members.now
                    var then = opened
                    then.models = members.then
                    guard let zoom = band.smear(since: then) else { return .scene(band) }
                    return .layer(Picture.Layer([.scene(then)], effects: [.zoom(zoom)]))
                }
            )
        }
    }

    func interpolated(since earlier: Picture.Scene, at share: Double) -> Self {
        var scene = self
        scene.camera = earlier.camera.interpolated(to: camera, at: share)
        var placed = earlier.models.makeIterator()
        for index in scene.models.indices {
            guard let then = placed.next() else { break }
            scene.models[index].transform = Self.interpolated(then.transform, scene.models[index].transform, at: share)
        }
        return scene
    }

    static func interpolated(_ first: Matrix<4, 4, Double>, _ second: Matrix<4, 4, Double>, at share: Double) -> Matrix<4, 4, Double> {
        if first == second || share == 0 { return first }
        if share == 1 { return second }
        guard let start = Matrix<4, 4, Double>.Rigid(first, within: 1e-6), let end = Matrix<4, 4, Double>.Rigid(second, within: 1e-6) else {
            return first.interpolated(to: second, at: share)
        }
        return start.interpolated(to: end, at: share).matrix
    }

    func places(among count: Int) -> [Int] {
        let nearness: [Double?] = models.map { model in
            let vertices = model.mesh.vertices
            guard !vertices.isEmpty else { return nil }
            let total = vertices.reduce((x: 0.0, y: 0.0, z: 0.0)) { sum, vertex in (sum.x + vertex[0], sum.y + vertex[1], sum.z + vertex[2]) }
            let size = Double(vertices.count)
            let mean = Point::Point<3, Double>([total.x / size, total.y / size, total.z / size])
            let distance = camera.distance(of: mean, in: model.transform)
            guard distance > 0, distance.isFinite, (1 / distance).isFinite else { return nil }
            return 1 / distance
        }
        let known = nearness.compactMap { $0 }
        let low = known.min() ?? 0
        let high = known.max() ?? 0
        return nearness.map { inverse in
            guard let inverse else { return count - 1 }
            guard high > low else { return 0 }
            return Swift.min(count - 1, Int(exactly: ((inverse - low) / (high - low) * Double(count)).rounded(.down)) ?? count - 1)
        }
    }

    public func smear(since earlier: Picture.Scene) -> Picture.Effect.Zoom? {
        var count = 0.0
        var sums = (px: 0.0, py: 0.0, qx: 0.0, qy: 0.0, pp: 0.0, pq: 0.0)
        var pairs: [(now: Picture.Plane.Point<2>, then: Picture.Plane.Point<2>)] = []
        for (index, model) in models.enumerated() {
            let now = camera.map(of: model.transform)
            let then = earlier.camera.map(of: index < earlier.models.count ? earlier.models[index].transform : model.transform)
            for vertex in model.mesh.vertices {
                guard let seen = position(of: vertex, through: now)?.point,
                    let normalized = Camera.normalized(vertex, through: then)
                else { continue }
                let was = Position(normalized, in: viewport).point
                count += 1
                sums.px += seen[0]
                sums.py += seen[1]
                sums.qx += was[0]
                sums.qy += was[1]
                sums.pp += seen[0] * seen[0] + seen[1] * seen[1]
                sums.pq += seen[0] * was[0] + seen[1] * was[1]
                pairs.append((seen, was))
            }
        }
        guard count >= 2 else { return nil }
        let mean = (x: sums.px / count, y: sums.py / count)
        let spread = sums.pp - (sums.px * sums.px + sums.py * sums.py) / count
        let together = sums.pq - (sums.px * sums.qx + sums.py * sums.qy) / count
        let scale = spread > 0 && (together / spread).isFinite ? together / spread : 1
        let shift = (x: sums.qx / count - scale * mean.x, y: sums.qy / count - scale * mean.y)
        let travel = pairs.map { pair in
            let x = scale * pair.now[0] + shift.x - pair.now[0]
            let y = scale * pair.now[1] + shift.y - pair.now[1]
            return (x * x + y * y).squareRoot()
        }
        guard let largest = travel.max(), largest >= 0x1p-20, largest.isFinite else { return nil }
        let amount = (1 - scale).magnitude >= 1e-6 ? 1 - scale : 1e-6
        let target = (x: scale * mean.x + shift.x, y: scale * mean.y + shift.y)
        return Picture.Effect.Zoom(
            center: Picture.Plane.Point<2>([mean.x + (target.x - mean.x) / amount, mean.y + (target.y - mean.y) / amount]),
            amount: amount
        )
    }
}
